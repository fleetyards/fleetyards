import { HardpointCategoryEnum, type LoadoutSlot } from "@/services/fyApi";
import { filedCategory } from "@/frontend/composables/useComponentFitting";

export type MarkerKind = "guns" | "missiles" | "countermeasures" | "thrusters";

export const MARKER_KINDS: MarkerKind[] = [
  "guns",
  "missiles",
  "countermeasures",
  "thrusters",
];

const KIND_CATEGORIES: Record<MarkerKind, HardpointCategoryEnum[]> = {
  guns: [
    HardpointCategoryEnum.WEAPONS,
    HardpointCategoryEnum.WEAPON_MOUNTS,
    HardpointCategoryEnum.TURRET,
  ],
  missiles: [
    HardpointCategoryEnum.MISSILES,
    HardpointCategoryEnum.MISSILE_RACKS,
    HardpointCategoryEnum.BOMBS,
    HardpointCategoryEnum.BOMBCOMPARTMENTS,
  ],
  countermeasures: [HardpointCategoryEnum.COUNTERMEASURES],
  thrusters: [
    HardpointCategoryEnum.MAIN_THRUSTERS,
    HardpointCategoryEnum.RETRO_THRUSTERS,
    HardpointCategoryEnum.VTOL_THRUSTERS,
    HardpointCategoryEnum.MANEUVERING_THRUSTERS,
  ],
};

export const markerKindOf = (category?: HardpointCategoryEnum) =>
  MARKER_KINDS.find(
    (kind) => !!category && KIND_CATEGORIES[kind].includes(category),
  );

export interface MarkedSlot {
  // The slot's path, which is also the id its mount carries on the holo.
  path: string;
  kind: MarkerKind;
  // The hardpoint rows to light up with it: its own and those it sits in.
  hardpointIds: string[];
}

const filled = (slot: LoadoutSlot) =>
  !slot.emptied && !!(slot.fitted ?? slot.stock);

// The parts a loadout carries that a blueprint marks. A turret and the guns on
// it are one kind, so only the innermost of a kind is marked: a turret with two
// guns is two guns, not three, and an empty turret is still one.
export const markedSlots = (
  slots: LoadoutSlot[],
  prefix = "",
  ancestors: string[] = [],
): MarkedSlot[] =>
  slots.flatMap((slot) => {
    if (!filled(slot)) return [];

    const path = `${prefix}${slot.name}`;
    const hardpointIds = [...ancestors, slot.hardpointId];
    const inner = markedSlots(slot.slots, `${path}/`, hardpointIds);
    const kind = markerKindOf(filedCategory(slot));

    if (!kind || inner.some((marked) => marked.kind === kind)) return inner;

    return [{ path, kind, hardpointIds }, ...inner];
  });

export const markerCounts = (marked: MarkedSlot[]) =>
  Object.fromEntries(
    MARKER_KINDS.map((kind) => [
      kind,
      marked.filter((slot) => slot.kind === kind).length,
    ]),
  ) as Record<MarkerKind, number>;
