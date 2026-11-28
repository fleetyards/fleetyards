import { Box3, Group, Vector3 } from "three";
import {
  blueprintCamera,
  captureSize,
  encodeSrgb,
  projectMounts,
  projectPoints,
} from "./blueprint";

// A ship 100 long on z (nose at -50), 40 wide on x and 10 tall on y.
const box = new Box3(new Vector3(-20, -5, -50), new Vector3(20, 5, 50));

const mountAt = (id: string, position: [number, number, number]) => {
  const mount = new Group();
  mount.position.fromArray(position);
  mount.userData.mountId = id;
  return mount;
};

const root = new Group();
root.add(
  mountAt("nose", [0, 0, -50]),
  mountAt("tail", [0, 0, 50]),
  mountAt("starboard", [20, 0, 0]),
  mountAt("roof", [0, 5, 0]),
);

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
});

describe("projectMounts", () => {
  it("puts the nose on the left of the top and side views", () => {
    const top = projectMounts(root, blueprintCamera(box, "top").camera);
    const side = projectMounts(root, blueprintCamera(box, "side").camera);

    expect(top.nose[0]).toBeCloseTo(0);
    expect(top.tail[0]).toBeCloseTo(1);
    expect(side.nose[0]).toBeCloseTo(0);
  });

  it("puts starboard at the top of the top view", () => {
    const top = projectMounts(root, blueprintCamera(box, "top").camera);

    expect(top.starboard[1]).toBeCloseTo(0);
  });

  it("puts the roof at the top of the side view", () => {
    const side = projectMounts(root, blueprintCamera(box, "side").camera);

    expect(side.roof[1]).toBeCloseTo(0);
  });

  it("shows starboard on the left from the front and on the right from behind", () => {
    const front = projectMounts(root, blueprintCamera(box, "front").camera);
    const rear = projectMounts(root, blueprintCamera(box, "rear").camera);

    expect(front.starboard[0]).toBeCloseTo(0);
    expect(rear.starboard[0]).toBeCloseTo(1);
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

describe("projectPoints", () => {
  it("carries a point in the model's frame through its scale", () => {
    const scaled = new Group();
    scaled.scale.setScalar(2);

    const top = projectPoints(scaled, blueprintCamera(box, "top").camera, {
      nose: [0, 0, -25],
    });

    expect(top.nose[0]).toBeCloseTo(0);
    expect(top.nose[1]).toBeCloseTo(0.5);
  });
});
