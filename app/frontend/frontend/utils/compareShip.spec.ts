import { describe, expect, it } from "vitest";
import {
  compareLoadoutsRoute,
  compareShipKey,
  parseCompareShip,
} from "./compareShip";

describe("compareShip", () => {
  it("reads a ship alone, as links from before loadouts name it", () => {
    expect(parseCompareShip("aegs-gladius")).toEqual({
      slug: "aegs-gladius",
      loadoutId: undefined,
    });
  });

  it("reads back the ship and loadout it wrote", () => {
    expect(parseCompareShip(compareShipKey("aegs-gladius", "l1"))).toEqual({
      slug: "aegs-gladius",
      loadoutId: "l1",
    });
  });

  it("puts the ship as it comes beside its loadouts", () => {
    expect(compareLoadoutsRoute("aegs-gladius", ["l1", "l2"])).toEqual({
      name: "compare",
      query: {
        models: ["aegs-gladius", "aegs-gladius:l1", "aegs-gladius:l2"],
      },
    });
  });
});
