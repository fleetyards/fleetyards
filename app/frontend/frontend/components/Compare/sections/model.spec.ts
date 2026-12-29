import { describe, expect, it, vi } from "vitest";
import type { WeaponRackSlot } from "@/services/fyApi";
import type { CompareShip } from "@/frontend/components/Compare/types";
import { useModelSections } from "./model";

vi.mock("@/shared/composables/useI18n", () => ({
  useI18n: () => ({
    t: (key: string, options?: { size?: number }) =>
      options?.size === undefined ? key : `S${options.size}`,
    toNumber: (value: number) => String(value),
  }),
}));

const slot = (
  minSize: number,
  maxSize: number,
  subTypes: string[] = [],
): WeaponRackSlot => ({
  minSize,
  maxSize,
  types: [{ type: "WeaponPersonal", subTypes }],
});

const rifle = slot(2, 4);
const anyWeapon = slot(0, 4);
const pistol = slot(1, 1);
const gadget = slot(1, 2, ["Gadget"]);

const ship = (key: string, count: number, slots: WeaponRackSlot[]) =>
  ({
    key,
    metrics: {},
    weaponRacks: slots.length ? [{ key: "rack", count, slots }] : [],
  }) as unknown as CompareShip;

const rackRows = (ships: CompareShip[]) =>
  useModelSections(ships, () => []).weaponRacks.value?.rows.map((row) =>
    row.kind === "value"
      ? [row.label, ...row.cells.map((cell) => cell.value)]
      : [],
  );

describe("the weapon racks the compare page shows", () => {
  it("counts slots in total and by what they take and how large, with a gap for a ship without racks", () => {
    expect(
      rackRows([
        ship("a", 4, [pistol, rifle, gadget]),
        ship("b", 1, [anyWeapon]),
        ship("c", 0, []),
      ]),
    ).toEqual([
      ["labels.weaponRacks.slots", "12", "1", undefined],
      ["labels.weaponRacks.categories.weapon S4", "4", "1", undefined],
      ["labels.weaponRacks.categories.weapon S1", "4", undefined, undefined],
      ["labels.weaponRacks.categories.gadget S2", "4", undefined, undefined],
    ]);
  });

  it("drops the section when no compared ship has racks", () => {
    expect(rackRows([ship("a", 0, [])])).toBeUndefined();
  });
});
