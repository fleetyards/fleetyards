import { describe, expect, it } from "vitest";
import { countOperations, preferServer, withSchemaServer } from "./spec";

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
