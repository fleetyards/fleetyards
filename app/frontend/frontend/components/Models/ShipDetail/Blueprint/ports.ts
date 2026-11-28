import { Matrix4, Quaternion, Vector3 } from "three";
import type { LoadoutSlot, ModelLoadoutPreviewPort } from "@/services/fyApi";
import { portTree } from "@/frontend/utils/loadoutPreview";

export type SlotPosition = [x: number, y: number, z: number];

type PortNode = ReturnType<typeof portTree>[number];

const UNIT = new Vector3(1, 1, 1);

const sameName = (a: string, b: string) => a.toLowerCase() === b.toLowerCase();

// Where each slot sits on the hull, in the holo's own frame, by its path. A
// nested port is placed in its parent's frame, so each is carried through the
// ports above it. This holds for a part the hull mesh draws itself -- a gun
// baked into the hull has no mount of its own to read a place from.
export const slotPositions = (
  ports: ModelLoadoutPreviewPort[],
  slots: LoadoutSlot[],
): Record<string, SlotPosition> => {
  const positions: Record<string, SlotPosition> = {};

  const walk = (
    nodes: PortNode[],
    levelSlots: LoadoutSlot[],
    prefix: string,
    frame: Matrix4,
  ) => {
    nodes.forEach(({ port, children }) => {
      const pose = frame
        .clone()
        .multiply(
          new Matrix4().compose(
            new Vector3().fromArray(port.position),
            new Quaternion().fromArray(port.rotation),
            UNIT,
          ),
        );
      const slot = levelSlots.find((candidate) =>
        sameName(candidate.name, port.name),
      );

      if (slot) {
        const path = `${prefix}${slot.name}`;
        positions[path] = new Vector3()
          .setFromMatrixPosition(pose)
          .toArray() as SlotPosition;
        walk(children, slot.slots, `${path}/`, pose);
      } else {
        // A port the loadout has no slot for -- a docked vehicle's own -- keeps
        // the level's slots for the ports under it.
        walk(children, levelSlots, prefix, pose);
      }
    });
  };

  walk(portTree(ports), slots, "", new Matrix4());

  return positions;
};
