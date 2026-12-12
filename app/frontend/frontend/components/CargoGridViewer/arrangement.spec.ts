import { describe, expect, it } from "vitest";
import type { CargoHold } from "@/services/fyApi";
import {
  holdKeys,
  landingSpot,
  liftable,
  pinPlacements,
  restsOnPinned,
  type HoldGridState,
} from "./arrangement";

const hold = (x: number, y: number, z: number, name?: string): CargoHold =>
  ({
    name,
    dimensions: { x: x * 1.25, y: y * 1.25, z: z * 1.25 },
    capacity: x * y * z,
    maxContainerSize: { size: 32 },
    limits: {},
  }) as unknown as CargoHold;

const grid = (key: string, x: number, y: number, z: number): HoldGridState => ({
  key,
  gridX: x,
  gridY: y,
  gridZ: z,
  maxSize: 32,
  occupied: new Uint8Array(x * y * z),
});

describe("holdKeys", () => {
  it("tells holds of one size apart by their order among them", () => {
    expect(holdKeys([hold(8, 4, 4), hold(2, 2, 2), hold(8, 4, 4)])).toEqual([
      "||8x4x4|0",
      "||2x2x2|0",
      "||8x4x4|1",
    ]);
  });

  it("keeps a hold's name when another one is added before it", () => {
    const [before] = holdKeys([hold(8, 4, 4, "Main")]);
    const after = holdKeys([hold(2, 2, 2, "Module"), hold(8, 4, 4, "Main")]);

    expect(after[1]).toBe(before);
  });
});

describe("pinPlacements", () => {
  const requests = [{ size: 8, quantity: 2, positionId: "p1" }];

  it("stands a placed crate where it was put and packs the rest", () => {
    const grids = [grid("a", 4, 4, 4)];
    const { pinned, remaining } = pinPlacements(
      [
        {
          positionId: "p1",
          hold: "a",
          x: 2,
          y: 2,
          z: 0,
          rotated: false,
          size: 8,
        },
      ],
      requests,
      grids,
    );

    expect(pinned).toHaveLength(1);
    expect(pinned[0].spot).toMatchObject({ x: 2, y: 2, z: 0 });
    expect(remaining).toEqual([{ size: 8, quantity: 1, positionId: "p1" }]);
  });

  it("drops a placement over a gap", () => {
    const { pinned } = pinPlacements(
      [
        {
          positionId: "p1",
          hold: "a",
          x: 0,
          y: 0,
          z: 2,
          rotated: false,
          size: 8,
        },
      ],
      requests,
      [grid("a", 4, 4, 4)],
    );

    expect(pinned).toHaveLength(0);
  });

  it("stands a crate on one placed below it, whatever order they come in", () => {
    const { pinned } = pinPlacements(
      [
        {
          positionId: "p1",
          hold: "a",
          x: 0,
          y: 0,
          z: 2,
          rotated: false,
          size: 8,
        },
        {
          positionId: "p1",
          hold: "a",
          x: 0,
          y: 0,
          z: 0,
          rotated: false,
          size: 8,
        },
      ],
      requests,
      [grid("a", 4, 4, 4)],
    );

    expect(pinned).toHaveLength(2);
  });

  it("drops placements beyond what the position is drawn in", () => {
    const { pinned, remaining } = pinPlacements(
      [
        {
          positionId: "p1",
          hold: "a",
          x: 0,
          y: 0,
          z: 0,
          rotated: false,
          size: 8,
        },
        {
          positionId: "p1",
          hold: "a",
          x: 2,
          y: 0,
          z: 0,
          rotated: false,
          size: 8,
        },
      ],
      [{ size: 8, quantity: 1, positionId: "p1" }],
      [grid("a", 4, 4, 4)],
    );

    expect(pinned).toHaveLength(1);
    expect(remaining).toEqual([]);
  });

  it("drops a placement of another size or in a hold that is gone", () => {
    const { pinned } = pinPlacements(
      [
        {
          positionId: "p1",
          hold: "a",
          x: 0,
          y: 0,
          z: 0,
          rotated: false,
          size: 4,
        },
        {
          positionId: "p1",
          hold: "gone",
          x: 0,
          y: 0,
          z: 0,
          rotated: false,
          size: 8,
        },
      ],
      requests,
      [grid("a", 4, 4, 4)],
    );

    expect(pinned).toHaveLength(0);
  });

  it("turns a crate across the hold", () => {
    const { pinned } = pinPlacements(
      [
        {
          positionId: "p1",
          hold: "a",
          x: 0,
          y: 0,
          z: 0,
          rotated: true,
          size: 32,
        },
      ],
      [{ size: 32, quantity: 1, positionId: "p1" }],
      [grid("a", 2, 8, 2)],
    );

    expect(pinned[0].spot).toMatchObject({ cx: 2, cy: 8 });
  });
});

describe("liftable", () => {
  it("refuses a crate with another on it", () => {
    const state = grid("a", 2, 2, 2);
    state.occupied.fill(1);

    expect(liftable({ x: 0, y: 0, z: 0, cx: 2, cy: 2, cz: 1 }, state)).toBe(
      false,
    );
    expect(liftable({ x: 0, y: 0, z: 1, cx: 2, cy: 2, cz: 1 }, state)).toBe(
      true,
    );
  });
});

describe("landingSpot", () => {
  it("lands on the floor of an empty hold, about the point", () => {
    expect(
      landingSpot({ x: 3, y: 2 }, { cx: 2, cy: 2, cz: 2 }, grid("a", 6, 4, 4)),
    ).toEqual({ spot: { x: 2, y: 1, z: 0, cx: 2, cy: 2, cz: 2 }, fits: true });
  });

  it("lands on top of what stands there", () => {
    const state = grid("a", 2, 2, 4);
    state.occupied.fill(1, 0, 8);

    expect(landingSpot({ x: 1, y: 1 }, { cx: 2, cy: 2, cz: 2 }, state)).toEqual(
      {
        spot: { x: 0, y: 0, z: 2, cx: 2, cy: 2, cz: 2 },
        fits: true,
      },
    );
  });

  it("moves off uneven ground to the nearest floor beside it", () => {
    const state = grid("a", 4, 2, 4);
    // One cell of the floor layer taken, under half the crate.
    state.occupied[0] = 1;

    expect(landingSpot({ x: 1, y: 1 }, { cx: 2, cy: 2, cz: 2 }, state)).toEqual(
      {
        spot: { x: 1, y: 0, z: 0, cx: 2, cy: 2, cz: 2 },
        fits: true,
      },
    );
  });

  it("moves onto the stack it hangs half over", () => {
    const state = grid("a", 4, 2, 4);
    // A crate of one layer in the right half of the floor.
    for (const cell of [2, 3, 6, 7]) state.occupied[cell] = 1;

    expect(
      landingSpot({ x: 2.4, y: 1 }, { cx: 2, cy: 2, cz: 1 }, state),
    ).toEqual({
      spot: { x: 2, y: 0, z: 1, cx: 2, cy: 2, cz: 1 },
      fits: true,
    });
  });

  it("skips spots the caller refuses", () => {
    const state = grid("a", 4, 2, 4);
    for (const cell of [0, 1, 4, 5]) state.occupied[cell] = 1;

    expect(
      landingSpot(
        { x: 1, y: 1 },
        { cx: 2, cy: 2, cz: 1 },
        state,
        ({ z }) => z === 0,
      ),
    ).toEqual({ spot: { x: 2, y: 0, z: 0, cx: 2, cy: 2, cz: 1 }, fits: true });
  });

  it("does not fit where nothing near holds it up", () => {
    const state = grid("a", 2, 2, 2);
    // One cell of the floor layer taken, under a quarter of the crate.
    state.occupied[0] = 1;

    expect(
      landingSpot({ x: 1, y: 1 }, { cx: 2, cy: 2, cz: 2 }, state).fits,
    ).toBe(false);
  });

  it("stays inside the hold", () => {
    expect(
      landingSpot({ x: 40, y: -3 }, { cx: 2, cy: 2, cz: 2 }, grid("a", 6, 4, 4))
        .spot,
    ).toMatchObject({ x: 4, y: 0 });
  });
});

describe("restsOnPinned", () => {
  it("refuses a crate on one the view packs by itself", () => {
    const pinned = new Uint8Array(2 * 2 * 2);
    const spot = { x: 0, y: 0, z: 1, cx: 2, cy: 2, cz: 1 };

    expect(restsOnPinned(spot, { gridX: 2, gridY: 2 }, pinned)).toBe(false);

    pinned.fill(1, 0, 4);
    expect(restsOnPinned(spot, { gridX: 2, gridY: 2 }, pinned)).toBe(true);
  });
});
