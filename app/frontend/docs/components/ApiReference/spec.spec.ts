import { describe, expect, it } from "vitest";
import {
  buildCatalogue,
  countOperations,
  curlCommand,
  filterCatalogue,
  preferServer,
  requestUrl,
  schemaExample,
  schemaFields,
  withSchemaServer,
  type OpenApiSpec,
} from "./spec";

const servers = [
  { url: "http://api.fleetyards.test/v1", description: "Dev Server" },
  { url: "https://api.fleetyards.net/v1", description: "Production Server" },
  { url: "https://api.fleetyards.dev/v1", description: "Staging Server" },
];

describe("preferServer", () => {
  it("moves the server the schema is served from to the front", () => {
    const result = preferServer(
      servers,
      "https://api.fleetyards.net/v1/schema.yaml",
    );

    expect(result?.map((server) => server.description)).toEqual([
      "Production Server",
      "Dev Server",
      "Staging Server",
    ]);
  });

  it("does not take a host that only shares a prefix", () => {
    const result = preferServer(
      [
        { url: "https://fleetyards.net/oauth" },
        { url: "https://fleetyards.dev/oauth" },
      ],
      "https://fleetyards.dev/oauth/v1/schema.yaml",
    );

    expect(result?.[0].url).toBe("https://fleetyards.dev/oauth");
  });

  it("keeps the order when no server matches", () => {
    expect(preferServer(servers, "https://example.com/schema.yaml")).toEqual(
      servers,
    );
  });
});

describe("withSchemaServer", () => {
  it("adds the host the API schema is served from", () => {
    const result = withSchemaServer(
      servers,
      "http://localhost:8304/api/v1/schema.yaml",
    );

    expect(result?.[0]).toEqual({
      url: "http://localhost:8304/api/v1",
      description: "This server",
    });
    expect(result).toHaveLength(4);
  });

  it("keeps the auth API at its own path, not the schema's", () => {
    const result = withSchemaServer(
      [
        { url: "http://fleetyards.test/oauth", description: "Dev Server" },
        { url: "https://fleetyards.net/oauth", description: "Production" },
      ],
      "http://localhost:8304/oauth/v1/schema.yaml",
    );

    expect(result?.[0].url).toBe("http://localhost:8304/oauth");
  });

  it("only reorders when a listed server matches", () => {
    const result = withSchemaServer(
      servers,
      "https://api.fleetyards.net/v1/schema.yaml",
    );

    expect(result?.map((server) => server.description)).toEqual([
      "Production Server",
      "Dev Server",
      "Staging Server",
    ]);
  });
});

describe("countOperations", () => {
  it("counts methods and skips path-level keys", () => {
    expect(
      countOperations({
        paths: {
          "/models": { get: {}, parameters: [] },
          "/models/{slug}": { get: {}, put: {}, delete: {} },
        },
      }),
    ).toBe(4);
  });
});

const catalogueSpec: OpenApiSpec = {
  security: [],
  components: {
    securitySchemes: {
      Oauth2: { type: "oauth2" },
      SessionCookie: { type: "apiKey" },
    },
    parameters: {
      PageParameter: {
        name: "page",
        in: "query",
        schema: { type: "integer" },
      },
    },
    schemas: {
      Vehicle: {
        type: "object",
        required: ["name"],
        properties: {
          name: { type: "string", description: "The ship's name" },
          state: { type: "string", enum: ["active", "sold"] },
          createdAt: { type: "string", format: "date-time" },
          parent: { $ref: "#/components/schemas/Vehicle" },
        },
      },
      VehicleList: {
        type: "object",
        properties: {
          items: {
            type: "array",
            items: { $ref: "#/components/schemas/Vehicle" },
          },
        },
      },
    },
  },
  paths: {
    "/models": {
      get: {
        tags: ["Models"],
        operationId: "listModels",
        summary: "Models List",
      },
    },
    "/hangar": {
      get: {
        tags: ["Hangar"],
        operationId: "hangar",
        summary: "Your personal Hangar",
        parameters: [
          { $ref: "#/components/parameters/PageParameter" } as never,
        ],
        security: [
          { SessionCookie: [] },
          { Oauth2: ["hangar", "hangar:read"] },
        ],
        responses: {
          "200": {
            description: "successful",
            content: {
              "application/json": {
                schema: { $ref: "#/components/schemas/VehicleList" },
              },
            },
          },
        },
      },
      delete: {
        tags: ["Hangar"],
        operationId: "destroyHangar",
        security: [{ Oauth2: ["hangar:write"] }],
      },
    },
    "/vehicles/{id}": {
      parameters: [{ name: "id", in: "path", schema: { type: "string" } }],
      put: { tags: ["Vehicles"], operationId: "updateVehicle" },
    },
    "/odd": {
      get: { tags: ["Zeta"], operationId: "odd" },
    },
  },
};

describe("buildCatalogue", () => {
  const areas = buildCatalogue(catalogueSpec);
  const hangar = areas
    .flatMap((area) => area.groups)
    .find((group) => group.tag === "Hangar")!;

  it("sorts groups into areas, with unknown tags last", () => {
    expect(areas.map((area) => area.name)).toEqual([
      "Ships",
      "Your hangar",
      "More",
    ]);
    expect(areas[1].groups.map((group) => group.tag)).toEqual([
      "Hangar",
      "Vehicles",
    ]);
  });

  it("counts a group's endpoints by method", () => {
    expect(hangar.methods).toEqual([
      { method: "get", count: 1 },
      { method: "delete", count: 1 },
    ]);
    expect(hangar.public).toBe(false);
  });

  it("collects the OAuth scopes and resolves referenced parameters", () => {
    const [list] = hangar.operations;
    expect(list.scopes).toEqual(["hangar", "hangar:read"]);
    expect(list.public).toBe(false);
    expect(list.parameters).toMatchObject([
      { name: "page", in: "query", type: "integer", editable: true },
    ]);
  });

  it("merges path-level parameters and marks path parameters required", () => {
    const vehicle = areas[1].groups[1].operations[0];
    expect(vehicle.parameters).toMatchObject([
      { name: "id", in: "path", required: true },
    ]);
  });

  it("treats an operation without security as public", () => {
    expect(areas[0].groups[0].operations[0].public).toBe(true);
  });
});

describe("filterCatalogue", () => {
  const areas = buildCatalogue(catalogueSpec);

  it("keeps only matching endpoints and drops empty groups", () => {
    const result = filterCatalogue(areas, "personal");
    expect(result).toHaveLength(1);
    expect(result[0].groups[0].operations.map((op) => op.id)).toEqual([
      "hangar",
    ]);
  });

  it("returns everything for an empty query", () => {
    expect(filterCatalogue(areas, "  ")).toBe(areas);
  });
});

describe("schemaFields", () => {
  it("lists an object's properties, following arrays and references", () => {
    expect(
      schemaFields(catalogueSpec, {
        $ref: "#/components/schemas/VehicleList",
      }),
    ).toMatchObject([{ name: "items", type: "Vehicle[]", required: false }]);

    expect(
      schemaFields(catalogueSpec, { $ref: "#/components/schemas/Vehicle" }),
    ).toMatchObject([
      {
        name: "name",
        type: "string",
        required: true,
        description: "The ship's name",
      },
      { name: "state", values: ["active", "sold"] },
      { name: "createdAt", type: "string" },
      { name: "parent", type: "Vehicle" },
    ]);
  });
});

describe("schemaExample", () => {
  it("builds a sample body and stops at a schema that refers to itself", () => {
    expect(
      schemaExample(catalogueSpec, { $ref: "#/components/schemas/Vehicle" }),
    ).toEqual({
      name: "string",
      state: "active",
      createdAt: "2955-01-01T12:00:00Z",
      parent: {},
    });
  });
});

describe("requestUrl and curlCommand", () => {
  const areas = buildCatalogue(catalogueSpec);
  const [vehicle] = areas[1].groups[1].operations;
  const [list] = areas[1].groups[0].operations;

  it("fills path parameters and adds query values", () => {
    expect(
      requestUrl("https://api.fleetyards.net/v1/", vehicle, { id: "a b" }),
    ).toBe("https://api.fleetyards.net/v1/vehicles/a%20b");
    expect(
      requestUrl("https://api.fleetyards.net/v1", list, { page: "2" }),
    ).toBe("https://api.fleetyards.net/v1/hangar?page=2");
  });

  it("writes a curl command with a token placeholder and the body", () => {
    expect(curlCommand("https://api.fleetyards.net/v1", list)).toBe(
      [
        "curl 'https://api.fleetyards.net/v1/hangar'",
        "-H 'Accept: application/json'",
        '-H "Authorization: Bearer $TOKEN"',
      ].join(" \\\n  "),
    );
    expect(
      curlCommand(
        "https://api.fleetyards.net/v1",
        vehicle,
        { id: "1" },
        '{"name":"it\'s"}',
      ),
    ).toContain("-X PUT 'https://api.fleetyards.net/v1/vehicles/1'");
    expect(
      curlCommand(
        "https://api.fleetyards.net/v1",
        vehicle,
        { id: "1" },
        '{"name":"it\'s"}',
      ),
    ).toContain(`--data '{"name":"it'\\''s"}'`);
  });
});
