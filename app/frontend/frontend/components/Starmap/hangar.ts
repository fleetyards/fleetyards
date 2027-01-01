import { LocationKindEnum, type MarkerKindEnum } from "@/services/fyApi";
import type {
  HangarStarmap,
  HangarStarmapLastSeen,
  HangarStarmapShip,
  LocationPerson,
  Marker,
  SharedMarker,
} from "@/services/fyApi";

/** A place marked in game: the reader's own, or one shared with them. */
export type StarmapMarker = Marker & Partial<Pick<SharedMarker, "user">>;

/**
 * What a place on the map holds for the reader: their ships left there,
 * whether their last flight ended there, who of their friends and fleet mates
 * is there, and what was marked there in game.
 */
export interface StarmapMark {
  ships: HangarStarmapShip[];
  people: LocationPerson[];
  markers: StarmapMarker[];
  lastSeen: boolean;
}

const emptyMark = (): StarmapMark => ({
  ships: [],
  people: [],
  markers: [],
  lastSeen: false,
});

// The nearest of a place and the places it lies in that the map draws: a
// hangar in Lorville shows on Lorville, and on Hurston from the systems' ring
// up to Stanton.
export const drawnIn = (path: string[], keys: Set<string>) =>
  path.find((key) => keys.has(key)) ?? null;

export const starmapMarks = (
  keys: Set<string>,
  data: HangarStarmap | null | undefined,
  people: LocationPerson[] = [],
  markers: StarmapMarker[] = [],
) => {
  const marks = new Map<string, StarmapMark>();

  const markOf = (path: string[]) => {
    const key = drawnIn(path, keys);
    if (!key) return null;

    const mark = marks.get(key) ?? emptyMark();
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

  for (const marker of markers) {
    markOf(marker.path)?.markers.push(marker);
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

/** Whether the reader shares this marker of theirs with anybody. */
export const isShared = (marker: StarmapMarker) =>
  !marker.user && (marker.squad || marker.friends || marker.fleets.length > 0);

/** What was marked in game at a place or in it. */
export const markersAt = (
  key: string | null | undefined,
  markers: StarmapMarker[],
) => (key ? markers.filter((marker) => marker.path.includes(key)) : []);

/**
 * Marked in open space, where nothing on the map stands for it: only these are
 * drawn where they are. Planets turn, and the map doesn't know how far, so the
 * pin of a marker on the ground stands over its place or planet instead.
 */
export const isAdrift = (marker: StarmapMarker) =>
  !marker.position.body && marker.location?.kind === LocationKindEnum.SYSTEM;

export const markerTooltip = (
  marker: StarmapMarker,
  t: (scope: string, options?: Record<string, unknown>) => string,
) =>
  [
    marker.name,
    marker.note,
    marker.user
      ? t("starmap.markers.sharedBy", { name: marker.user.username })
      : "",
  ]
    .filter(Boolean)
    .join("\n");

// By the kinds the overlay offers.
const MARKER_ICONS: Record<MarkerKindEnum, string> = {
  spot: "fa-location-dot",
  ship: "fa-rocket",
  cave: "fa-mountain",
  outpost: "fa-house",
  wreck: "fa-box-open",
  resource: "fa-gem",
  danger: "fa-triangle-exclamation",
  meeting: "fa-users",
};

export const markerIcon = (kind: MarkerKindEnum) => MARKER_ICONS[kind];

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
    mark.markers.length
      ? `${t("starmap.markers.count", {
          count: mark.markers.length,
        })}: ${namesOf(mark.markers.map((marker) => marker.name))}`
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
    const mark = marks.get(key) ?? emptyMark();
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
