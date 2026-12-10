import { describe, expect, it } from "vitest";
import { Box3, Vector3 } from "three";
import { LineMaterial } from "three/examples/jsm/lines/LineMaterial.js";
import { LineSegments2 } from "three/examples/jsm/lines/LineSegments2.js";
import { buildHoldMarking } from "./holdMarking";

describe("buildHoldMarking", () => {
  const { marking } = buildHoldMarking(
    [4, 2, 6],
    "#82dbc5",
    new LineMaterial(),
  );

  it("spans the hold", () => {
    const size = new Box3().setFromObject(marking).getSize(new Vector3());

    expect(size.x).toBeCloseTo(4);
    expect(size.y).toBeCloseTo(2, 1);
    expect(size.z).toBeCloseTo(6);
  });

  it("draws its heavy line along the floor only", () => {
    const heavy = marking.children.find(
      (child) => child instanceof LineSegments2,
    );
    const { min, max } = new Box3().setFromObject(heavy!);

    expect(min.y).toBeCloseTo(-1, 1);
    expect(max.y).toBeCloseTo(-1, 1);
  });
});
