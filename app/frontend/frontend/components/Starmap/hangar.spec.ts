import {
  LocationKindEnum,
  MarkerKindEnum,
  type HangarStarmap,
  type HangarStarmapShip,
  type LocationPerson,
} from "@/services/fyApi";
import {
  heldAt,
  isAdrift,
  isShared,
  markersAt,
  markerTooltip,
  markTooltip,
  marksByPlace,
  peopleAt,
  starmapMarks,
  type StarmapMarker,
} from "./hangar";

const location: HangarStarmapShip["location"] = {
  id: "lorville",
  name: "Lorville",
  slug: "lorville",
  kind: LocationKindEnum.CITY,
  parentName: "Hurston",
};

const ship = (vehicleId: string, path: string[]): HangarStarmapShip => ({
  vehicleId,
  name: null,
  modelName: "Cutlass Black",
  modelSlug: "cutlass-black",
  angledView: null,
  locationSyncedAt: null,
  location,
  path,
});

const data: HangarStarmap = {
  ships: [
    ship("a", ["hangar", "lorville", "hurston", "stanton"]),
    ship("b", ["lorville", "hurston", "stanton"]),
    ship("c", ["port", "crusader", "stanton"]),
  ],
  lastSeen: {
    location,
    path: ["hangar", "lorville", "hurston", "stanton"],
    at: "2026-12-04T19:38:00Z",
  },
};

const person = (id: string, path: string[]): LocationPerson => ({
  id,
  username: id,
  currentLocation: location,
  path,
  friend: true,
  fleets: [],
});

const people = [
  person("alpha", ["lorville", "hurston", "stanton"]),
  person("bravo", ["ruin", "pyro"]),
];

const marker = (
  id: string,
  path: string[],
  body: string | null = "Stanton1",
): StarmapMarker => ({
  id,
  name: id,
  note: "",
  kind: MarkerKindEnum.CAVE,
  near: null,
  ship: null,
  received: false,
  squad: false,
  friends: false,
  fleets: [],
  position: {
    system: "stanton",
    body,
    pos: [1, 2, 3],
    at: "2026-12-04T19:38:00Z",
    gameTime: null,
  },
  location: body
    ? location
    : { ...location, id: "stanton", kind: LocationKindEnum.SYSTEM },
  path,
});

const vehicleIds = (ships: HangarStarmapShip[]) =>
  ships.map((entry) => entry.vehicleId);

describe("starmapMarks", () => {
  it("puts each ship on the nearest place the map draws", () => {
    const marks = starmapMarks(new Set(["lorville", "hurston", "port"]), data);

    expect(vehicleIds(marks.get("lorville")!.ships)).toEqual(["a", "b"]);
    expect(marks.get("lorville")!.lastSeen).toBe(true);
    expect(vehicleIds(marks.get("port")!.ships)).toEqual(["c"]);
    expect(marks.get("port")!.lastSeen).toBe(false);
    expect(marks.has("hurston")).toBe(false);
  });

  it("gathers them on their systems on the ring", () => {
    const marks = starmapMarks(new Set(["stanton", "pyro"]), data);

    expect([...marks.keys()]).toEqual(["stanton"]);
    expect(marks.get("stanton")!.ships).toHaveLength(3);
  });

  it("puts each person on the nearest place the map draws", () => {
    const marks = starmapMarks(new Set(["stanton", "pyro"]), null, people);

    expect(marks.get("stanton")!.people.map((entry) => entry.id)).toEqual([
      "alpha",
    ]);
    expect(marks.get("pyro")!.people.map((entry) => entry.id)).toEqual([
      "bravo",
    ]);
    expect(marks.get("pyro")!.ships).toEqual([]);
  });

  it("puts each marker on the nearest place the map draws", () => {
    const markers = [
      marker("loot", ["lorville", "hurston", "stanton"]),
      marker("drift", ["stanton"], null),
    ];
    const names = (keys: string[], key: string) =>
      starmapMarks(new Set(keys), null, [], markers)
        .get(key)
        ?.markers.map((entry) => entry.name);

    expect(names(["hurston"], "hurston")).toEqual(["loot"]);
    expect(names(["stanton"], "stanton")).toEqual(["loot", "drift"]);
    expect(markersAt("hurston", markers)).toEqual([markers[0]]);
    expect(markers.map(isAdrift)).toEqual([false, true]);
  });

  it("marks nothing without data or a place it can show", () => {
    expect(starmapMarks(new Set(["stanton"]), undefined).size).toBe(0);
    expect(starmapMarks(new Set(["pyro"]), data).size).toBe(0);
  });
});

describe("heldAt", () => {
  it("lists what is at a place or anywhere in it", () => {
    const held = heldAt("hurston", data);

    expect(held.ships.map((entry) => entry.vehicleId)).toEqual(["a", "b"]);
    expect(held.lastSeen).toBe(data.lastSeen);
    expect(heldAt("crusader", data).lastSeen).toBeNull();
  });
});

describe("peopleAt", () => {
  it("lists who is at a place or anywhere in it", () => {
    expect(peopleAt("hurston", people).map((entry) => entry.id)).toEqual([
      "alpha",
    ]);
    expect(peopleAt(null, people)).toEqual([]);
  });
});

describe("marksByPlace", () => {
  it("counts what is at a place on it and on every place it lies in", () => {
    const marks = marksByPlace(data, people);

    expect(marks.get("stanton")!.ships).toHaveLength(3);
    expect(marks.get("stanton")!.people).toHaveLength(1);
    expect(marks.get("hurston")!.ships).toHaveLength(2);
    expect(marks.get("hurston")!.lastSeen).toBe(true);
    expect(marks.get("crusader")!.lastSeen).toBe(false);
    expect(marks.get("pyro")!.people).toHaveLength(1);
  });
});

describe("markTooltip", () => {
  const t = (scope: string, options?: Record<string, unknown>) =>
    typeof options?.count === "number" ? `${scope}(${options.count})` : scope;

  it("names the ships and the people, a line each", () => {
    const mark = marksByPlace(data, people).get("stanton")!;

    expect(markTooltip(mark, t).split("\n")).toEqual([
      "starmap.hangar.ships(3): Cutlass Black, Cutlass Black, Cutlass Black",
      "starmap.people.count(1): alpha",
      "starmap.hangar.lastSeen",
    ]);
  });

  it("tells whether the reader shares a marker, with whomever", () => {
    const loot = marker("loot", ["stanton"]);
    const fleets = [{ id: "f1", name: "Ninetails", slug: "ninetails" }];

    expect(
      [
        loot,
        { ...loot, squad: true },
        { ...loot, friends: true },
        { ...loot, fleets },
        { ...loot, fleets, user: { id: "u1", username: "alpha" } },
      ].map(isShared),
    ).toEqual([false, true, true, true, false]);
  });

  it("names the markers, and says who shares one", () => {
    const loot = marker("loot", ["stanton"]);
    const mark = starmapMarks(new Set(["stanton"]), null, [], [loot]).get(
      "stanton",
    )!;

    expect(markTooltip(mark, t)).toBe("starmap.markers.count(1): loot");
    expect(
      markerTooltip(
        { ...loot, note: "two boxes", user: { id: "u1", username: "alpha" } },
        t,
      ).split("\n"),
    ).toEqual(["loot", "two boxes", "starmap.markers.sharedBy"]);
  });

  it("counts the names past the first few", () => {
    const crowd = Array.from({ length: 7 }, (_, index) =>
      person(`p${index}`, ["stanton"]),
    );
    const mark = marksByPlace(null, crowd).get("stanton")!;

    expect(markTooltip(mark, t, "members")).toBe(
      "starmap.members.count(7): p0, p1, p2, p3, p4 starmap.group.more(2)",
    );
  });
});
