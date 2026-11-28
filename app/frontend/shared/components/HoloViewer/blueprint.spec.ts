import { Box3, Vector3 } from "three";
import { blueprintCamera, captureSize, encodeSrgb } from "./blueprint";

// A ship 100 long on z (nose at -50), 40 wide on x and 10 tall on y.
const box = new Box3(new Vector3(-20, -5, -50), new Vector3(20, 5, 50));

const projected = (
  view: "top" | "side" | "front" | "rear",
  point: number[],
) => {
  const position = new Vector3()
    .fromArray(point)
    .project(blueprintCamera(box, view).camera);

  return [(position.x + 1) / 2, (1 - position.y) / 2];
};

describe("blueprintCamera", () => {
  it("frames the top view to the length and the beam", () => {
    const { width, height } = blueprintCamera(box, "top");

    expect(width).toBeCloseTo(100);
    expect(height).toBeCloseTo(40);
  });

  it("frames the side view to the length and the height", () => {
    const { width, height } = blueprintCamera(box, "side");

    expect(width).toBeCloseTo(100);
    expect(height).toBeCloseTo(10);
  });

  it("frames the end views to the beam and the height", () => {
    expect(blueprintCamera(box, "front").width).toBeCloseTo(40);
    expect(blueprintCamera(box, "rear").height).toBeCloseTo(10);
  });

  it("puts the nose on the left of the top and side views", () => {
    expect(projected("top", [0, 0, -50])[0]).toBeCloseTo(0);
    expect(projected("top", [0, 0, 50])[0]).toBeCloseTo(1);
    expect(projected("side", [0, 0, -50])[0]).toBeCloseTo(0);
  });

  it("puts starboard at the top of the top view and the roof on top of the side", () => {
    expect(projected("top", [20, 0, 0])[1]).toBeCloseTo(0);
    expect(projected("side", [0, 5, 0])[1]).toBeCloseTo(0);
  });

  it("shows starboard on the left from the front and on the right from behind", () => {
    expect(projected("front", [20, 0, 0])[0]).toBeCloseTo(0);
    expect(projected("rear", [20, 0, 0])[0]).toBeCloseTo(1);
  });
});

describe("captureSize", () => {
  it("keeps the view's proportions with its longest side at full size", () => {
    expect(captureSize(100, 40)).toEqual({ width: 2048, height: 819 });
  });
});

describe("encodeSrgb", () => {
  it("lifts linear colour to sRGB and leaves alpha alone", () => {
    const pixels = encodeSrgb(Uint8Array.from([0, 64, 255, 128]));

    expect(Array.from(pixels)).toEqual([0, 137, 255, 128]);
  });
});
