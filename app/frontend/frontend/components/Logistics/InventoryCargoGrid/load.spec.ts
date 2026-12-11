import { describe, expect, it } from "vitest";
import { CARGO_SIZES } from "@/frontend/components/CargoGrids/cargoSets";
import type { InventoryStockRecord } from "@/frontend/types/logistics";
import type { CargoHold } from "@/services/fyApi";
import { MAX_CONTAINERS, drawable, inventoryLoad, stowedGoods } from "./load";

const record = (
  attributes: Partial<InventoryStockRecord>,
): InventoryStockRecord => ({
  id: "position",
  name: "Gold",
  category: "commodity",
  unit: "scu",
  netQuantity: 1,
  ...attributes,
});

const gold = { type: "Commodity", slug: "gold" };

// So many SCU cells long, wide and high.
const hold = (x: number, y: number, z: number, size = 32): CargoHold => ({
  dimensions: { x: x * 1.25, y: y * 1.25, z: z * 1.25 },
  capacity: x * y * z,
  maxContainerSize: { size, dimensions: { x: 1, y: 1, z: 1 } },
  limits: {} as CargoHold["limits"],
});

const anySize = () => CARGO_SIZES;

const pieces = (requests: { size: number; quantity: number }[]) =>
  requests.map(({ size, quantity }) => `${quantity}x${size}`);

describe("stowedGoods", () => {
  it("adds the lots of a commodity up, whatever their names", () => {
    const { goods } = stowedGoods(
      [
        record({ item: gold, volumeScu: 10.4 }),
        record({ item: gold, name: "My gold", volumeScu: 5.2 }),
      ],
      "Gear",
    );

    expect(goods).toEqual([{ label: "Gold", commodity: "gold", scu: 16 }]);
  });

  it("puts gear together and keeps a commodity typed by hand apart", () => {
    const { goods } = stowedGoods(
      [
        record({ name: "Loot", volumeScu: 3 }),
        record({ name: "Rifle", category: "weapon", volumeScu: 0.02 }),
        record({ name: "Medpen", category: "consumable", volumeScu: 0.01 }),
      ],
      "Gear",
    );

    expect(goods.map(({ label, scu }) => [label, scu])).toEqual([
      ["Loot", 3],
      ["Gear", 1],
    ]);
  });

  it("does not round a float's noise up to another container", () => {
    const { goods } = stowedGoods(
      [
        record({ volumeScu: 1.1 }),
        record({ volumeScu: 2.2 }),
        record({ volumeScu: 2.7 }),
      ],
      "Gear",
    );

    expect(goods[0].scu).toBe(6);
  });

  it("counts what nothing has measured", () => {
    const { goods, unmeasured } = stowedGoods(
      [record({ volumeScu: null }), record({})],
      "Gear",
    );

    expect(goods).toEqual([]);
    expect(unmeasured).toBe(2);
  });
});

describe("inventoryLoad", () => {
  const goods = (scu: number) => [{ label: "Gold", commodity: "gold", scu }];

  it("takes the fewest containers without a ship", () => {
    expect(pieces(inventoryLoad(goods(43), anySize, []))).toEqual([
      "1x32",
      "1x8",
      "1x2",
      "1x1",
    ]);
  });

  it("takes only the containers the commodity comes in, down to the rest", () => {
    expect(pieces(inventoryLoad(goods(43), () => [8], []))).toEqual([
      "5x8",
      "1x2",
      "1x1",
    ]);
  });

  it("takes none larger than the hold does", () => {
    expect(
      pieces(inventoryLoad(goods(32), anySize, [hold(8, 2, 2, 8)])),
    ).toEqual(["4x8"]);
  });

  it("takes smaller ones where the largest do not all go in", () => {
    // Two holds of 24 cells: one 32 SCU container fits neither.
    expect(
      pieces(inventoryLoad(goods(48), anySize, [hold(6, 2, 2), hold(6, 2, 2)])),
    ).toEqual(["2x24"]);
  });

  it("leaves an overloaded ship its largest containers", () => {
    expect(pieces(inventoryLoad(goods(64), anySize, [hold(8, 2, 2)]))).toEqual([
      "2x32",
    ]);
  });
});

describe("drawable", () => {
  it("draws a load as it is", () => {
    const requests = [{ size: 32, quantity: 4 }];

    expect(drawable(requests)).toEqual({
      requests,
      drawnScu: 128,
      totalScu: 128,
    });
  });

  it("cuts a vast one down without dropping any of its goods", () => {
    const { requests, drawnScu, totalScu } = drawable([
      { size: 32, quantity: MAX_CONTAINERS * 3 },
      { size: 1, quantity: 1 },
    ]);

    expect(requests.map(({ quantity }) => quantity)[1]).toBe(1);
    expect(drawnScu).toBeLessThan(totalScu);
    expect(requests[0].quantity).toBeLessThanOrEqual(MAX_CONTAINERS);
  });
});
