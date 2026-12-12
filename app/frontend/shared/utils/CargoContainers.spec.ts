import { describe, expect, it } from "vitest";
import { packGrid, placeInGrid } from "./CargoContainers";

const scu = (placements: ReturnType<typeof packGrid>) =>
  placements.reduce((sum, placement) => sum + placement.size, 0);

describe("packGrid", () => {
  it("fills a grid with the largest containers first", () => {
    const placements = packGrid(8, 2, 2);

    expect(placements).toEqual([
      { size: 32, x: 0, y: 0, z: 0, cx: 8, cy: 2, cz: 2 },
    ]);
  });

  it("fills every cell of a grid that no single container matches", () => {
    // The Caterpillar's module grid: 4 x 6 cells, 4 high.
    const placements = packGrid(4, 6, 4);

    expect(scu(placements)).toBe(96);
    expect(placements.every((placement) => placement.size === 24)).toBe(true);
  });

  it("keeps to the largest container a grid takes", () => {
    expect(packGrid(8, 2, 2, 16).map((placement) => placement.size)).toEqual([
      16, 16,
    ]);
  });

  it("places nothing in a grid under one cell", () => {
    expect(packGrid(0, 3, 3)).toEqual([]);
  });
});

describe("placeInGrid", () => {
  const box = (x: number, y: number, z: number) => ({
    size: x * y * z,
    x,
    y,
    z,
  });

  it("turns a box on the floor before stacking it", () => {
    // A 3 x 2 grid, one layer of it taken by a 2 x 1 box along the far side.
    const occupied = new Uint8Array(3 * 3 * 2);
    placeInGrid(box(3, 1, 1), 3, 3, 2, occupied);

    expect(placeInGrid(box(2, 3, 1), 3, 3, 2, occupied)).toMatchObject({
      z: 0,
      cx: 3,
      cy: 2,
    });
  });

  it("never stands a box partly over a gap", () => {
    // A 4 x 2 floor with only its left half taken.
    const occupied = new Uint8Array(4 * 2 * 2);
    placeInGrid(box(2, 2, 1), 4, 2, 2, occupied);

    // The rest of the floor fits nothing 3 long, and the layer above has only
    // four cells with anything under them.
    expect(placeInGrid(box(3, 2, 1), 4, 2, 2, occupied)).toBeUndefined();
  });

  it("stacks a box on what wholly carries it", () => {
    const occupied = new Uint8Array(3 * 2 * 2);
    placeInGrid(box(3, 2, 1), 3, 2, 2, occupied);

    expect(placeInGrid(box(3, 2, 1), 3, 2, 2, occupied)).toMatchObject({
      z: 1,
    });
  });
});
