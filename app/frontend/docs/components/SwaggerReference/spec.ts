export interface OpenApiServer {
  url: string;
  description?: string;
}

interface OpenApiOAuthFlow {
  authorizationUrl?: string;
  tokenUrl?: string;
}

interface OpenApiSecurityScheme {
  flows?: { authorizationCode?: OpenApiOAuthFlow };
  openIdConnectUrl?: string;
}

export interface OpenApiSpec {
  openapi?: string;
  info?: { version?: string };
  servers?: OpenApiServer[];
  paths?: Record<string, Record<string, unknown>>;
  components?: {
    securitySchemes?: Record<string, OpenApiSecurityScheme>;
  };
}

const HTTP_METHODS = [
  "get",
  "put",
  "post",
  "delete",
  "options",
  "head",
  "patch",
  "trace",
];

export const countOperations = (spec: OpenApiSpec) =>
  Object.values(spec.paths || {}).reduce(
    (count, item) =>
      count +
      Object.keys(item).filter((key) => HTTP_METHODS.includes(key)).length,
    0,
  );

// The server the schema itself is served from goes first, so the reference
// tries requests against the environment the reader is looking at.
export const preferServer = (
  servers: OpenApiServer[] | undefined,
  schemaUrl: string,
) => {
  if (!servers?.length) return servers;

  const current = servers.find((server) =>
    schemaUrl.startsWith(`${server.url.replace(/\/$/, "")}/`),
  );
  if (!current) return servers;

  return [current, ...servers.filter((server) => server !== current)];
};
