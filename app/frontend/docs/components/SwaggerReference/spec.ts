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

// A schema served from a host it does not list, such as a local worktree, gets
// that host as its first server, so requests go where the reader is.
export const withSchemaServer = (
  servers: OpenApiServer[] | undefined,
  schemaUrl: string,
) => {
  const ordered = preferServer(servers, schemaUrl);
  if (!ordered?.length || ordered !== servers) return ordered;

  const schema = new URL(schemaUrl);
  for (const server of servers) {
    const serverPath = new URL(server.url).pathname.replace(/\/$/, "");
    const index = schema.pathname.indexOf(`${serverPath}/`);
    if (serverPath && index !== -1) {
      const url = `${schema.origin}${schema.pathname.slice(0, index + serverPath.length)}`;
      if (servers.some((known) => known.url === url)) return ordered;
      return [{ url, description: "This server" }, ...servers];
    }
  }

  return ordered;
};
