import {
  LocationKindEnum,
  type HangarStarmap,
  type HangarStarmapShip,
} from "@/services/fyApi";
import { heldAt, starmapMarks } from "./hangar";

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

describe("starmapMarks", () => {
  it("puts each ship on the nearest place the map draws", () => {
    const marks = starmapMarks(new Set(["lorville", "hurston", "port"]), data);

    expect(marks.get("lorville")).toEqual({ ships: 2, lastSeen: true });
    expect(marks.get("port")).toEqual({ ships: 1, lastSeen: false });
    expect(marks.has("hurston")).toBe(false);
  });

  it("gathers them on their systems on the ring", () => {
    const marks = starmapMarks(new Set(["stanton", "pyro"]), data);

    expect([...marks]).toEqual([["stanton", { ships: 3, lastSeen: true }]]);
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
