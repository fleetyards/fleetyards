import { describe, expect, it } from "vitest";
import { capacityPayload, capacityValues } from "./capacity";

const blank = {
  capacityScu: null,
  dimensionX: null,
  dimensionY: null,
  dimensionZ: null,
};

describe("capacityValues", () => {
  it("fills the form from what an inventory says it holds", () => {
    expect(
      capacityValues({ capacityScu: 500, dimensions: { x: 10, y: 7.5, z: 5 } }),
    ).toEqual({
      capacityScu: 500,
      dimensionX: 10,
      dimensionY: 7.5,
      dimensionZ: 5,
    });
  });

  it("leaves it blank for one that says nothing", () => {
    expect(capacityValues()).toEqual(blank);
  });
});

describe("capacityPayload", () => {
  it("sends what the form says, as numbers", () => {
    expect(
      capacityPayload({
        capacityScu: "500",
        dimensionX: "10",
        dimensionY: 7.5,
        dimensionZ: "5",
      }),
    ).toEqual({
      incomplete: [],
      data: { capacityScu: 500, dimensions: { x: 10, y: 7.5, z: 5 } },
    });
  });

  it("clears what was emptied", () => {
    expect(capacityPayload({ ...blank, capacityScu: "" })).toEqual({
      incomplete: [],
      data: { capacityScu: null, dimensions: null },
    });
  });

  it("names the measures a room is missing", () => {
    const { incomplete, data } = capacityPayload({
      ...blank,
      dimensionX: 10,
    });

    expect(incomplete).toEqual(["dimensionY", "dimensionZ"]);
    expect(data.dimensions).toBeNull();
  });
});
