import { describe, expect, it } from "vitest";
import {
  capacityPayload,
  capacityValues,
  roomCapacity,
  roomGiven,
} from "./capacity";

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
  it("sends a capacity as a number", () => {
    expect(capacityPayload({ ...blank, capacityScu: "500" })).toEqual({
      incomplete: [],
      data: { capacityScu: 500, dimensions: null },
    });
  });

  it("leaves the capacity to a room", () => {
    expect(
      capacityPayload({
        capacityScu: "500",
        dimensionX: "10",
        dimensionY: 7.5,
        dimensionZ: "5",
      }),
    ).toEqual({
      incomplete: [],
      data: { capacityScu: null, dimensions: { x: 10, y: 7.5, z: 5 } },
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

describe("roomCapacity", () => {
  it("is the whole SCU a room has space for", () => {
    expect(
      roomCapacity({
        ...blank,
        dimensionX: 10,
        dimensionY: "7.5",
        dimensionZ: 5,
      }),
    ).toBe(8 * 6 * 4);
    expect(
      roomCapacity({
        ...blank,
        dimensionX: 8.75,
        dimensionY: 3.7,
        dimensionZ: 1.25,
      }),
    ).toBe(7 * 2 * 1);
  });

  it("is nothing until all three measures are in", () => {
    expect(roomCapacity({ ...blank, dimensionX: 10 })).toBeUndefined();
  });
});

describe("roomGiven", () => {
  it("is any measure of a room filled in", () => {
    expect(roomGiven(blank)).toBe(false);
    expect(roomGiven({ ...blank, dimensionZ: "2" })).toBe(true);
  });
});
