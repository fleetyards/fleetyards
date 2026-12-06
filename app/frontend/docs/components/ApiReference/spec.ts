export interface OpenApiServer {
  url: string;
  description?: string;
}

interface OpenApiOAuthFlow {
  authorizationUrl?: string;
  tokenUrl?: string;
  scopes?: Record<string, string>;
}

interface OpenApiSecurityScheme {
  type?: string;
  flows?: { authorizationCode?: OpenApiOAuthFlow };
  openIdConnectUrl?: string;
}

export interface SchemaObject {
  $ref?: string;
  type?: string | string[];
  format?: string;
  description?: string;
  enum?: unknown[];
  example?: unknown;
  default?: unknown;
  nullable?: boolean;
  properties?: Record<string, SchemaObject>;
  required?: string[];
  items?: SchemaObject;
  additionalProperties?: boolean | SchemaObject;
  allOf?: SchemaObject[];
  oneOf?: SchemaObject[];
  anyOf?: SchemaObject[];
}

interface OpenApiParameter {
  $ref?: string;
  name: string;
  in: "path" | "query" | "header" | "cookie";
  required?: boolean;
  description?: string;
  schema?: SchemaObject;
}

interface OpenApiMediaType {
  schema?: SchemaObject;
}

interface OpenApiResponse {
  $ref?: string;
  description?: string;
  content?: Record<string, OpenApiMediaType>;
}

interface OpenApiOperation {
  tags?: string[];
  summary?: string;
  description?: string;
  operationId?: string;
  parameters?: OpenApiParameter[];
  requestBody?: { $ref?: string; content?: Record<string, OpenApiMediaType> };
  responses?: Record<string, OpenApiResponse>;
  security?: Record<string, string[]>[];
}

export interface OpenApiSpec {
  openapi?: string;
  info?: { version?: string };
  servers?: OpenApiServer[];
  paths?: Record<string, Record<string, unknown>>;
  security?: Record<string, string[]>[];
  components?: {
    securitySchemes?: Record<string, OpenApiSecurityScheme>;
    schemas?: Record<string, SchemaObject>;
    parameters?: Record<string, OpenApiParameter>;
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

const resolve = <T extends { $ref?: string }>(
  spec: OpenApiSpec,
  value: T | undefined,
): T | undefined => {
  let current = value;
  const seen = new Set<string>();
  while (current?.$ref && !seen.has(current.$ref)) {
    seen.add(current.$ref);
    current = current.$ref
      .replace(/^#\//, "")
      .split("/")
      .reduce<unknown>(
        (node, key) => (node as Record<string, unknown> | undefined)?.[key],
        spec,
      ) as T | undefined;
  }
  return current;
};

const refName = (ref: string) => ref.split("/").pop() || ref;

const mergeAllOf = (spec: OpenApiSpec, schema: SchemaObject): SchemaObject => {
  if (!schema.allOf) return schema;

  return schema.allOf.reduce<SchemaObject>(
    (merged, part) => {
      const resolved = mergeAllOf(spec, resolve(spec, part) || {});
      return {
        ...merged,
        ...resolved,
        properties: { ...merged.properties, ...resolved.properties },
        required: [...(merged.required || []), ...(resolved.required || [])],
      };
    },
    { ...schema, allOf: undefined },
  );
};

export const schemaType = (
  spec: OpenApiSpec,
  schema: SchemaObject | undefined,
): string => {
  if (!schema) return "";
  if (schema.$ref) return refName(schema.$ref);

  const variants = schema.oneOf || schema.anyOf;
  if (variants) {
    return variants.map((variant) => schemaType(spec, variant)).join(" | ");
  }
  if (schema.allOf?.length === 1) return schemaType(spec, schema.allOf[0]);

  const types = (
    Array.isArray(schema.type) ? schema.type : [schema.type || "object"]
  ).map((type) =>
    type === "array" ? `${schemaType(spec, schema.items) || "any"}[]` : type,
  );
  if (schema.nullable) types.push("null");

  return types.join(" | ");
};

export interface Field {
  name: string;
  type: string;
  required: boolean;
  description?: string;
  values?: string[];
}

export const schemaFields = (
  spec: OpenApiSpec,
  schema: SchemaObject | undefined,
): Field[] => {
  let resolved = resolve(spec, schema);
  if (!resolved) return [];
  resolved = mergeAllOf(spec, resolved);
  if (resolved.type === "array" && resolved.items) {
    return schemaFields(spec, resolved.items);
  }

  const required = resolved.required || [];
  return Object.entries(resolved.properties || {}).map(([name, property]) => {
    const target = resolve(spec, property);
    return {
      name,
      type: schemaType(spec, property),
      required: required.includes(name),
      description: property.description || target?.description,
      values: target?.enum?.map(String),
    };
  });
};

const MAX_EXAMPLE_DEPTH = 4;

const exampleString = (schema: SchemaObject) => {
  switch (schema.format) {
    case "date-time":
      return "2955-01-01T12:00:00Z";
    case "date":
      return "2955-01-01";
    case "uuid":
      return "6f9a1b52-3c2d-4e8f-9a0b-1c2d3e4f5a6b";
    case "uri":
    case "url":
      return "https://fleetyards.net";
    case "email":
      return "pilot@example.com";
    default:
      return "string";
  }
};

export const schemaExample = (
  spec: OpenApiSpec,
  schema: SchemaObject | undefined,
  depth = 0,
  seen: string[] = [],
): unknown => {
  if (!schema) return undefined;
  if (schema.$ref) {
    if (seen.includes(schema.$ref)) return {};
    return schemaExample(spec, resolve(spec, schema), depth, [
      ...seen,
      schema.$ref,
    ]);
  }
  if (schema.example !== undefined) return schema.example;
  if (schema.default !== undefined) return schema.default;
  if (schema.enum?.length) return schema.enum[0];

  const variant = schema.oneOf?.[0] || schema.anyOf?.[0];
  if (variant) return schemaExample(spec, variant, depth, seen);
  if (schema.allOf) {
    return schemaExample(spec, mergeAllOf(spec, schema), depth, seen);
  }

  const type = Array.isArray(schema.type)
    ? schema.type.find((candidate) => candidate !== "null")
    : schema.type;

  switch (type) {
    case "array":
      if (depth >= MAX_EXAMPLE_DEPTH) return [];
      return [schemaExample(spec, schema.items, depth + 1, seen)];
    case "string":
      return exampleString(schema);
    case "integer":
    case "number":
      return 0;
    case "boolean":
      return true;
    default: {
      if (depth >= MAX_EXAMPLE_DEPTH || !schema.properties) return {};
      return Object.fromEntries(
        Object.entries(schema.properties).map(([name, property]) => [
          name,
          schemaExample(spec, property, depth + 1, seen),
        ]),
      );
    }
  }
};

export interface Parameter extends Field {
  in: OpenApiParameter["in"];
  // Only plain values get an input when trying a request; an object such as
  // a ransack `q` is sent as nested query keys, which a single field cannot
  // describe.
  editable: boolean;
}

export interface Response {
  status: string;
  description?: string;
  schema?: SchemaObject;
}

export interface Operation {
  id: string;
  method: string;
  path: string;
  tag: string;
  summary?: string;
  description?: string;
  parameters: Parameter[];
  requestBody?: SchemaObject;
  responses: Response[];
  scopes: string[];
  public: boolean;
}

export interface Group {
  tag: string;
  slug: string;
  operations: Operation[];
  methods: { method: string; count: number }[];
  public: boolean;
}

export interface Area {
  name: string;
  groups: Group[];
}

const AREAS: { name: string; match: RegExp }[] = [
  {
    name: "Ships",
    match:
      /^(Models|ModelPaints|Components|Manufacturers|Equipment|Hardpoints|Loadouts|Compare|DressingRoom|Blueprints|Catalogue)/,
  },
  {
    name: "Your hangar",
    match: /^(Hangar|Vehicle|Wishlist|Imports|Cart|Me Hangar)/,
  },
  { name: "Fleets", match: /^(Fleet|fleet)/ },
  {
    name: "Trade & missions",
    match:
      /^(Commodities|TradeRoutes|Shops|Contracts|Missions|Game Missions|Payouts|Factions)/,
  },
  { name: "Universe", match: /^(Locations|Stations|Tours|Game Events)/ },
  { name: "Public profiles", match: /^Public/ },
  {
    name: "Account",
    match:
      /^(Me|Users|Sessions|Password|OTP|Notification|PushSubscriptions|Friends|OmniAuth|OauthApplications|UserFeatures|Supporters)/,
  },
];

const OTHER_AREA = "More";

export const areaFor = (tag: string) =>
  AREAS.find((area) => area.match.test(tag))?.name || OTHER_AREA;

export const slugify = (value: string) =>
  value
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-|-$/g, "");

const METHOD_ORDER = ["get", "post", "put", "patch", "delete"];

const toParameter = (
  spec: OpenApiSpec,
  raw: OpenApiParameter,
): Parameter | undefined => {
  const parameter = resolve(spec, raw);
  if (!parameter) return undefined;

  const schema = resolve(spec, parameter.schema);
  const type = schemaType(spec, parameter.schema);
  return {
    name: parameter.name,
    in: parameter.in,
    type,
    required: !!parameter.required || parameter.in === "path",
    description: parameter.description || schema?.description,
    values: schema?.enum?.map(String),
    editable: !!schema && !schema.properties && schema.type !== "object",
  };
};

const jsonSchema = (content?: Record<string, OpenApiMediaType>) =>
  (content?.["application/json"] || Object.values(content || {})[0])?.schema;

const oauthSchemes = (spec: OpenApiSpec) =>
  Object.entries(spec.components?.securitySchemes || {})
    .filter(([, scheme]) => scheme.type === "oauth2")
    .map(([name]) => name);

export const buildCatalogue = (spec: OpenApiSpec): Area[] => {
  const oauth = oauthSchemes(spec);
  const groups = new Map<string, Operation[]>();

  Object.entries(spec.paths || {}).forEach(([path, item]) => {
    const shared = (item.parameters as OpenApiParameter[] | undefined) || [];

    Object.entries(item)
      .filter(([method]) => HTTP_METHODS.includes(method))
      .forEach(([method, value]) => {
        const operation = value as OpenApiOperation;
        const tag = operation.tags?.[0] || OTHER_AREA;
        const security = operation.security ?? spec.security ?? [];
        const parameters = [...shared, ...(operation.parameters || [])]
          .map((parameter) => toParameter(spec, parameter))
          .filter((parameter): parameter is Parameter => !!parameter);

        const entry: Operation = {
          id: slugify(operation.operationId || `${method}-${path}`),
          method,
          path,
          tag,
          summary: operation.summary,
          description: operation.description,
          parameters,
          requestBody: jsonSchema(
            resolve(spec, operation.requestBody)?.content,
          ),
          responses: Object.entries(operation.responses || {}).map(
            ([status, response]) => {
              const resolved = resolve(spec, response);
              return {
                status,
                description: resolved?.description,
                schema: jsonSchema(resolved?.content),
              };
            },
          ),
          scopes: [
            ...new Set(
              security.flatMap((requirement) =>
                Object.entries(requirement)
                  .filter(([scheme]) => oauth.includes(scheme))
                  .flatMap(([, scopes]) => scopes),
              ),
            ),
          ],
          public:
            !security.length ||
            security.some((requirement) => !Object.keys(requirement).length),
        };

        groups.set(tag, [...(groups.get(tag) || []), entry]);
      });
  });

  const areas = new Map<string, Group[]>();
  [...groups.entries()]
    .sort(([a], [b]) => a.localeCompare(b))
    .forEach(([tag, operations]) => {
      const counts = new Map<string, number>();
      operations.forEach(({ method }) => {
        counts.set(method, (counts.get(method) || 0) + 1);
      });

      const group: Group = {
        tag,
        slug: slugify(tag),
        operations: operations.sort(
          (a, b) =>
            a.path.localeCompare(b.path) ||
            METHOD_ORDER.indexOf(a.method) - METHOD_ORDER.indexOf(b.method),
        ),
        methods: METHOD_ORDER.filter((method) => counts.has(method)).map(
          (method) => ({ method, count: counts.get(method) || 0 }),
        ),
        public: operations.every((operation) => operation.public),
      };

      const area = areaFor(tag);
      areas.set(area, [...(areas.get(area) || []), group]);
    });

  const order = [...AREAS.map((area) => area.name), OTHER_AREA];
  return order
    .filter((name) => areas.has(name))
    .map((name) => ({ name, groups: areas.get(name) || [] }));
};

export const filterCatalogue = (areas: Area[], query: string): Area[] => {
  const needle = query.trim().toLowerCase();
  if (!needle) return areas;

  const matches = (operation: Operation) =>
    [
      operation.path,
      operation.summary,
      operation.tag,
      operation.method,
      operation.id,
    ].some((value) => value?.toLowerCase().includes(needle));

  return areas
    .map((area) => ({
      ...area,
      groups: area.groups
        .map((group) => ({
          ...group,
          operations: group.operations.filter(matches),
        }))
        .filter((group) => group.operations.length),
    }))
    .filter((area) => area.groups.length);
};

export const requestUrl = (
  server: string,
  operation: Operation,
  values: Record<string, string>,
) => {
  const path = operation.path.replace(/\{([^}]+)\}/g, (match, name) =>
    values[name] ? encodeURIComponent(values[name]) : match,
  );

  const query = new URLSearchParams();
  operation.parameters
    .filter((parameter) => parameter.in === "query" && values[parameter.name])
    .forEach((parameter) => {
      query.append(parameter.name, values[parameter.name]);
    });

  const search = query.toString();
  return `${server.replace(/\/$/, "")}${path}${search ? `?${search}` : ""}`;
};

const shellQuote = (value: string) => `'${value.replace(/'/g, "'\\''")}'`;

export const curlCommand = (
  server: string,
  operation: Operation,
  values: Record<string, string> = {},
  body?: string,
) => {
  const lines = [
    `curl ${operation.method === "get" ? "" : `-X ${operation.method.toUpperCase()} `}${shellQuote(requestUrl(server, operation, values))}`,
    `-H 'Accept: application/json'`,
  ];
  if (!operation.public) lines.push(`-H "Authorization: Bearer $TOKEN"`);
  if (body?.trim()) {
    lines.push(`-H 'Content-Type: application/json'`);
    lines.push(`--data ${shellQuote(body.trim())}`);
  }

  return lines.join(" \\\n  ");
};
