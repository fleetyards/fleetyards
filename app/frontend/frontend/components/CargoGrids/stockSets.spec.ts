import { describe, expect, it } from "vitest";
import {
  CargoItemKindsEnum,
  CargoSetModesEnum,
  encodeCargoSets,
  parseCargoSets,
} from "./cargoSets";
import { setsFromStock, type CargoStock } from "./stockSets";

const pods: CargoStock = {
  category: "component",
  unit: "units",
  netQuantity: 2,
  volumeScu: 16,
  item: { type: "Component", slug: "misc-ore-pod" },
};

const commodity = (slug: string, netQuantity: number): CargoStock => ({
  category: "commodity",
  unit: "scu",
  netQuantity,
  volumeScu: netQuantity,
  item: { type: "Commodity", slug },
});

const podSet = {
  item: { kind: CargoItemKindsEnum.COMPONENT, slug: "misc-ore-pod" },
  mode: CargoSetModesEnum.COUNT,
  quantity: 2,
  size: 0,
};

const amount = (quantity: number, size: number, slug?: string) => ({
  commodity: slug,
  mode: CargoSetModesEnum.AMOUNT,
  quantity,
  size,
});

describe("setsFromStock", () => {
  it("loads a component as itself, its lots together", () => {
    expect(setsFromStock([pods, { ...pods, netQuantity: 1 }])).toEqual([
      { ...podSet, quantity: 3 },
    ]);
  });

  it("loads a storage container as itself", () => {
    expect(
      setsFromStock([
        {
          ...pods,
          category: "container",
          item: { type: "Equipment", slug: "stor-all-8" },
        },
      ])[0].item,
    ).toEqual({ kind: CargoItemKindsEnum.EQUIPMENT, slug: "stor-all-8" });
  });

  it("loads each commodity in containers the ship takes", () => {
    expect(
      setsFromStock(
        [commodity("gold", 60), commodity("gold", 40), commodity("tin", 5)],
        16,
      ),
    ).toEqual([amount(100, 16, "gold"), amount(5, 16, "tin")]);
  });

  it("loads everything else by its volume", () => {
    const named = { ...commodity("", 7.5), item: null };
    const gear = {
      ...pods,
      category: "weapon",
      volumeScu: 0.2,
      item: { type: "Equipment", slug: "p4-ar" },
    };
    const unmeasured = { ...pods, volumeScu: null };

    expect(
      setsFromStock([named, gear, unmeasured, commodity("gold", 2.5)]),
    ).toEqual([amount(2, 32, "gold"), amount(8, 32)]);
  });

  it("keeps in the address", () => {
    const query = encodeCargoSets([podSet, amount(8, 4, "gold")]);

    expect(query).toEqual({ cargo: "component/misc-ore-pod:2,gold:8@4" });
    expect(parseCargoSets(query)).toEqual([podSet, amount(8, 4, "gold")]);
    expect(parseCargoSets({ cargo: "component/misc-ore-pod:0" })).toEqual([]);
  });
});
