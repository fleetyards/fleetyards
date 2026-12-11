import { Matrix3, Matrix4, Quaternion, Vector3 } from "three";
import type { CargoHold } from "@/services/fyApi";

export type HoldPlacement = {
  // The hold's centre in metres, in the viewer's frame: x along the floor, y
  // up, z across it.
  centre: [number, number, number];
  // Its turn in that frame. Its own axes are its length (x), height (y) and
  // width (z), the ones its containers are packed along.
  rotation: [number, number, number, number];
  // How far it reaches along each of the viewer's axes, turned as it is.
  extent: [number, number, number];
};

// The tool's unturned hold lies a quarter turn from the hull holo's frame --
// the Caterpillar's modules are turned -90 degrees in the export and run
// along the tool's floor -- so the whole ship is turned by that first.
const SHIP_TURN = new Quaternion().setFromAxisAngle(
  new Vector3(0, 1, 0),
  -Math.PI / 2,
);

/**
 * Where the cargo grid tool draws a hold the hull export placed: its centre
 * and quaternion in the hull holo's frame (glTF, y up), turned into the
 * tool's.
 */
export const holdPlacement = (hold: CargoHold): HoldPlacement | undefined => {
  const { position, orientation } = hold;
  if (
    !position ||
    position.length !== 3 ||
    !orientation ||
    orientation.length !== 4
  )
    return undefined;

  const rotation = SHIP_TURN.clone().multiply(
    new Quaternion().fromArray(orientation).normalize(),
  );
  const centre = new Vector3().fromArray(position).applyQuaternion(SHIP_TURN);

  const { x: length, y: width, z: height } = hold.dimensions;
  const turn = new Matrix3()
    .setFromMatrix4(new Matrix4().makeRotationFromQuaternion(rotation))
    .toArray();
  const size = [length, height, width];

  // Column-major: element 3 * column + row.
  const extent = [0, 1, 2].map((row) =>
    [0, 1, 2].reduce(
      (sum, column) => sum + Math.abs(turn[3 * column + row]) * size[column],
      0,
    ),
  ) as [number, number, number];

  return {
    centre: centre.toArray(),
    rotation: rotation.toArray() as [number, number, number, number],
    extent,
  };
};
