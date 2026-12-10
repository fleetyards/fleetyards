import {
  BufferGeometry,
  DoubleSide,
  Float32BufferAttribute,
  Group,
  LineBasicMaterial,
  LineSegments,
  Mesh,
  MeshBasicMaterial,
  PlaneGeometry,
} from "three";
import { LineSegments2 } from "three/examples/jsm/lines/LineSegments2.js";
import { LineSegmentsGeometry } from "three/examples/jsm/lines/LineSegmentsGeometry.js";
import { SCU_UNIT } from "./constants";
import { type LineMaterial } from "three/examples/jsm/lines/LineMaterial.js";

const PLATE_OPACITY = 0.1;
const FRAME_OPACITY = 0.7;
// How far a tick reaches in from its upright.
const TICK = 0.2;
// Off the floor, for the plate not to flicker against the grid drawn on it.
const LIFT = 0.01;

const ring = (x: number, y: number, z: number) => {
  const corners = [
    [-x, y, -z],
    [x, y, -z],
    [x, y, z],
    [-x, y, z],
  ];

  return corners.flatMap((corner, index) => [
    ...corner,
    ...corners[(index + 1) % 4],
  ]);
};

// A hold marked out on its floor like a loading bay, under a thin frame with a
// tick for every SCU of its height: a heavy box would cage what it holds.
export const buildHoldMarking = (
  [width, height, depth]: [number, number, number],
  color: string,
  line: LineMaterial,
) => {
  const [x, y, z] = [width / 2, height / 2, depth / 2];
  const floor = -y + LIFT;
  const marking = new Group();

  const bay = new LineSegments2(
    new LineSegmentsGeometry().setPositions(ring(x, floor, z)),
    line,
  );

  const plate = new Mesh(
    new PlaneGeometry(width, depth),
    new MeshBasicMaterial({
      color,
      side: DoubleSide,
      transparent: true,
      opacity: PLATE_OPACITY,
      depthWrite: false,
    }),
  );
  plate.rotation.x = -Math.PI / 2;
  plate.position.y = floor;

  const posts = [-x, x].flatMap((px) =>
    [-z, z].flatMap((pz) => [px, floor, pz, px, y, pz]),
  );
  const ticks = Array.from(
    { length: Math.max(0, Math.ceil(height / SCU_UNIT - 1e-3) - 1) },
    (_, index) => -y + (index + 1) * SCU_UNIT,
  ).flatMap((ty) =>
    [-1, 1].flatMap((sx) =>
      [-1, 1].flatMap((sz) => [
        ...[sx * x, ty, sz * z, sx * (x - TICK), ty, sz * z],
        ...[sx * x, ty, sz * z, sx * x, ty, sz * (z - TICK)],
      ]),
    ),
  );
  const frame = new LineSegments(
    new BufferGeometry().setAttribute(
      "position",
      new Float32BufferAttribute([...posts, ...ticks, ...ring(x, y, z)], 3),
    ),
    new LineBasicMaterial({
      color,
      transparent: true,
      opacity: FRAME_OPACITY,
      depthWrite: false,
    }),
  );

  marking.add(plate, frame, bay);

  const dispose = () => {
    for (const { geometry } of [bay, plate, frame]) geometry.dispose();
    plate.material.dispose();
    frame.material.dispose();
  };

  return { marking, dispose };
};

export type HoldMarking = ReturnType<typeof buildHoldMarking>;
