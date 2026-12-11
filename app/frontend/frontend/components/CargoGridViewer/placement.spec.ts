import { describe, expect, it } from "vitest";
import type { CargoHold } from "@/services/fyApi";
import { holdPlacement } from "./placement";

const STRAIGHT = [0, 0, 0, 1];
const QUARTER = [0, -Math.SQRT1_2, 0, Math.SQRT1_2];

const hold = (
  position: number[],
  orientation: number[],
  dimensions: { x: number; y: number; z: number },
) => ({ position, orientation, dimensions }) as CargoHold;

const rounded = (values: number[]) =>
  values.map((value) => Math.round(value * 1000) / 1000 || 0);

describe("holdPlacement", () => {
  it("turns a grid the export leaves straight a quarter onto the floor", () => {
    // The Galaxy cargo module's left grid.
    const placed = holdPlacement(
      hold([-10.1, -0.5, 4.5], STRAIGHT, { x: 5, y: 20, z: 5 }),
    )!;

    expect(rounded(placed.centre)).toEqual([-4.5, -0.5, -10.1]);
    expect(rounded(placed.extent)).toEqual([20, 5, 5]);
  });

  it("lays a grid the export turns a quarter along the floor", () => {
    // The Caterpillar's fourth module beside its walkway.
    const module = holdPlacement(
      hold([0.625, -0.25, -2.625], QUARTER, { x: 5, y: 7.5, z: 5 }),
    )!;
    const walkway = holdPlacement(
      hold([-3.75, -1.5, -2.625], QUARTER, { x: 5, y: 1.25, z: 2.5 }),
    )!;

    expect(rounded(module.extent)).toEqual([5, 5, 7.5]);
    expect(rounded(module.rotation)).toEqual([0, -1, 0, 0]);
    expect(rounded(walkway.extent)).toEqual([5, 2.5, 1.25]);
  });

  it("keeps a grid on its side, as the Hull C's stand around its spine", () => {
    // Its top inner grid: up runs along the spine, its length out from it.
    const placed = holdPlacement(
      hold([0, 13.72, 9.41], [0.5, 0.5, 0.5, 0.5], { x: 10, y: 10, z: 7.5 }),
    )!;

    expect(rounded(placed.centre)).toEqual([-9.41, 13.72, 0]);
    expect(rounded(placed.extent)).toEqual([7.5, 10, 10]);
  });

  it("reaches further along the floor for a grid turned by an eighth", () => {
    const eighth = [0, Math.sin(Math.PI / 8), 0, Math.cos(Math.PI / 8)];
    const placed = holdPlacement(
      hold([0, 0, 0], eighth, { x: 4, y: 4, z: 2 }),
    )!;

    expect(rounded(placed.extent)).toEqual([5.657, 2, 5.657]);
  });

  it("places nothing without the export's values", () => {
    expect(
      holdPlacement({ dimensions: { x: 1, y: 1, z: 1 } } as CargoHold),
    ).toBeUndefined();
  });
});
