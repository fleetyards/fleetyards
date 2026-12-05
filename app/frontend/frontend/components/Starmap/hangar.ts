import type {
  HangarStarmap,
  HangarStarmapLastSeen,
  HangarStarmapShip,
  LocationPerson,
} from "@/services/fyApi";

/**
 * What a place on the map holds for the reader: their ships left there,
 * whether their last flight ended there, and who of their friends and fleet
 * mates is there.
 */
export interface StarmapMark {
  ships: HangarStarmapShip[];
  people: LocationPerson[];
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
  people: LocationPerson[] = [],
) => {
  const marks = new Map<string, StarmapMark>();

  const markOf = (path: string[]) => {
    const key = drawnIn(path, keys);
    if (!key) return null;

    const mark = marks.get(key) ?? { ships: [], people: [], lastSeen: false };
    marks.set(key, mark);
    return mark;
  };

  for (const ship of data?.ships ?? []) {
    markOf(ship.path)?.ships.push(ship);
  }

  const seen = data?.lastSeen ? markOf(data.lastSeen.path) : null;
  if (seen) seen.lastSeen = true;

  for (const person of people) {
    markOf(person.path)?.people.push(person);
  }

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

/** Who of the reader's friends and fleet mates is at a place or in it. */
export const peopleAt = (
  key: string | null | undefined,
  people: LocationPerson[] | null | undefined,
) =>
  key && people ? people.filter((person) => person.path.includes(key)) : [];

export type StarmapPeopleLabel = "people" | "members";

// The most names a mark's tooltip lists of each; the rest are counted.
const TOOLTIP_NAMES = 5;

/** What a mark holds, a line each for its ships, its people and the flight. */
export const markTooltip = (
  mark: StarmapMark,
  t: (scope: string, options?: Record<string, unknown>) => string,
  peopleLabel: StarmapPeopleLabel = "people",
) => {
  const namesOf = (names: string[]) =>
    [
      names.slice(0, TOOLTIP_NAMES).join(", "),
      names.length > TOOLTIP_NAMES
        ? t("starmap.group.more", { count: names.length - TOOLTIP_NAMES })
        : "",
    ]
      .filter(Boolean)
      .join(" ");

  return [
    mark.ships.length
      ? `${t("starmap.hangar.ships", { count: mark.ships.length })}: ${namesOf(
          mark.ships.map(
            (ship) => ship.name || ship.modelName || t("starmap.route.ship"),
          ),
        )}`
      : "",
    mark.people.length
      ? `${t(`starmap.${peopleLabel}.count`, {
          count: mark.people.length,
        })}: ${namesOf(mark.people.map((person) => person.username))}`
      : "",
    mark.lastSeen ? t("starmap.hangar.lastSeen") : "",
  ]
    .filter(Boolean)
    .join("\n");
};

/**
 * What every place holds, counted on the place and on each place it lies in:
 * a ship in Lorville counts on Lorville, Hurston and Stanton.
 */
export const marksByPlace = (
  data: HangarStarmap | null | undefined,
  people: LocationPerson[] = [],
) => {
  const marks = new Map<string, StarmapMark>();
  const markOf = (key: string) => {
    const mark = marks.get(key) ?? { ships: [], people: [], lastSeen: false };
    marks.set(key, mark);
    return mark;
  };

  for (const ship of data?.ships ?? []) {
    for (const key of ship.path) markOf(key).ships.push(ship);
  }
  for (const key of data?.lastSeen?.path ?? []) markOf(key).lastSeen = true;
  for (const person of people) {
    for (const key of person.path) markOf(key).people.push(person);
  }

  return marks;
};
