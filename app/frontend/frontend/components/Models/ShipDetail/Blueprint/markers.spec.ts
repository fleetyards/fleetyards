import { HardpointCategoryEnum, type LoadoutSlot } from "@/services/fyApi";
import { markedSlots, markerCounts } from "./markers";

const part = { id: "part", name: "Part", slug: "part" };

const slot = (
  name: string,
  category: HardpointCategoryEnum,
  slots: LoadoutSlot[] = [],
  extra: Partial<LoadoutSlot> = {},
): LoadoutSlot =>
  ({
    name,
    hardpointId: `hp-${name}`,
    category,
    types: [],
    editable: true,
    stock: part,
    slots,
    ...extra,
  }) as LoadoutSlot;

describe("markedSlots", () => {
  it("marks the guns on a turret, not the turret", () => {
    const marked = markedSlots([
      slot("turret_front", HardpointCategoryEnum.TURRET, [
        slot("gun_left", HardpointCategoryEnum.WEAPONS),
        slot("gun_right", HardpointCategoryEnum.WEAPONS),
      ]),
    ]);

    expect(marked.map((m) => m.path)).toEqual([
      "turret_front/gun_left",
      "turret_front/gun_right",
    ]);
    expect(marked[0].hardpointIds).toEqual(["hp-turret_front", "hp-gun_left"]);
  });

  it("marks an empty turret once", () => {
    const marked = markedSlots([
      slot("turret_rear", HardpointCategoryEnum.TURRET, [
        slot("gun", HardpointCategoryEnum.WEAPONS, [], { emptied: true }),
      ]),
    ]);

    expect(marked.map((m) => m.path)).toEqual(["turret_rear"]);
  });

  it("leaves out what is not fitted", () => {
    const marked = markedSlots([
      slot("rack", HardpointCategoryEnum.MISSILE_RACKS, [], {
        stock: undefined,
      }),
    ]);

    expect(marked).toEqual([]);
  });

  it("leaves out parts a blueprint does not mark", () => {
    expect(markedSlots([slot("cooler", HardpointCategoryEnum.COOLER)])).toEqual(
      [],
    );
  });
});

describe("markerCounts", () => {
  it("counts each kind", () => {
    const counts = markerCounts(
      markedSlots([
        slot("main", HardpointCategoryEnum.MAIN_THRUSTERS),
        slot("vtol", HardpointCategoryEnum.VTOL_THRUSTERS),
        slot("cm", HardpointCategoryEnum.COUNTERMEASURES),
      ]),
    );

    expect(counts).toEqual({
      guns: 0,
      missiles: 0,
      countermeasures: 1,
      thrusters: 2,
    });
  });
});
