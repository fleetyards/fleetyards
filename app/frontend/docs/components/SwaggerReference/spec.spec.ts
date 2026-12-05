import { describe, expect, it } from "vitest";
import { countOperations, preferServer } from "./spec";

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
