import { describe, expect, it } from "vitest";
import type { RouteRecordRaw } from "vue-router";
import { routes } from "./routes";

const childrenOf = (records: RouteRecordRaw[]): RouteRecordRaw[] =>
  records.flatMap((record) => [
    ...(record.children || []),
    ...childrenOf(record.children || []),
  ]);

describe("docs routes", () => {
  // The sidebar links a section to its only visible child by name, so an
  // unnamed one would send the nav item nowhere.
  it("hides every unnamed child route from the navigation", () => {
    const unnamedVisible = childrenOf(routes).filter(
      (route) => !route.name && route.meta?.nav !== "hidden",
    );

    expect(unnamedVisible.map((route) => route.path)).toEqual([]);
  });
});
