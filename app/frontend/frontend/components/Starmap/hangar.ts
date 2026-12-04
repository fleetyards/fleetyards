import type {
  HangarStarmap,
  HangarStarmapLastSeen,
  HangarStarmapShip,
} from "@/services/fyApi";

/**
 * What of the reader's own a place on the map holds: how many of their ships
 * were left there, and whether their last flight ended there.
 */
export interface StarmapMark {
  ships: number;
  lastSeen: boolean;
}

// The nearest of a place and the places it lies in that the map draws: a
// hangar in Lorville shows on Lorville, and on Hurston from the systems' ring
// up to Stanton.
const drawnIn = (path: string[], keys: Set<string>) =>
  path.find((key) => keys.has(key)) ?? null;

export const starmapMarks = (
  keys: Set<string>,
  data: HangarStarmap | null | undefined,
) => {
  const marks = new Map<string, StarmapMark>();
  if (!data) return marks;

  const markOf = (path: string[]) => {
    const key = drawnIn(path, keys);
    if (!key) return null;

    const mark = marks.get(key) ?? { ships: 0, lastSeen: false };
    marks.set(key, mark);
    return mark;
  };

  for (const ship of data.ships) {
    const mark = markOf(ship.path);
    if (mark) mark.ships += 1;
  }

  const seen = data.lastSeen ? markOf(data.lastSeen.path) : null;
  if (seen) seen.lastSeen = true;

  return marks;
};

/** The ships left at a place or anywhere in it, and whether the player was. */
export const heldAt = (
  key: string | null | undefined,
  data: HangarStarmap | null | undefined,
): { ships: HangarStarmapShip[]; lastSeen: HangarStarmapLastSeen | null } => {
  if (!key || !data) return { ships: [], lastSeen: null };

  return {
    ships: data.ships.filter((ship) => ship.path.includes(key)),
    lastSeen: data.lastSeen?.path.includes(key) ? data.lastSeen : null,
  };
};
