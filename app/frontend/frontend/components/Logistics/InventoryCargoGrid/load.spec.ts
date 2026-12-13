import { describe, expect, it } from "vitest";
import { CARGO_SIZES } from "@/frontend/components/CargoGrids/cargoSets";
import type { InventoryStockRecord } from "@/frontend/types/logistics";
import type { CargoHold } from "@/services/fyApi";
import { goodsColor } from "@/frontend/components/CargoGridViewer/constants";
import {
  MAX_CONTAINERS,
  capacityUse,
  drawable,
  inventoryLoad,
  roomHold,
  stowedGoods,
} from "./load";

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

const orePod = record({
  name: "Drake Ore Pod",
  category: "component",
  unit: "units",
  netQuantity: 2,
  volumeScu: 32,
  item: { type: "Component", slug: "drake-ore-pod" },
});

const orePodModel = {
  id: "component/drake-ore-pod",
  name: "Drake Ore Pod",
  cells: { x: 4, y: 2, z: 2 },
  modelUrl: "ore-pod.glb",
};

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
        record({ id: "mine", item: gold, name: "My gold", volumeScu: 5.2 }),
      ],
      "Gear",
    );

    expect(goods).toEqual([{ label: "Gold", commodity: "gold", scu: 16 }]);
  });

  it("names the one position goods are, so their crates can be stood by hand", () => {
    const { goods } = stowedGoods(
      [
        record({ item: gold, volumeScu: 10, quality: 400 }),
        record({ item: gold, volumeScu: 6, quality: 900 }),
        record({ id: "gear", name: "Rifle", category: "weapon", volumeScu: 1 }),
      ],
      "Gear",
    );

    expect(goods).toEqual([
      { label: "Gold", commodity: "gold", scu: 16, positionId: "position" },
      { label: "Gear", scu: 1 },
    ]);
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

  it("keeps a component the grid has a model for as itself", () => {
    const { goods } = stowedGoods(
      [orePod, record({ name: "Rifle", category: "weapon", volumeScu: 1 })],
      "Gear",
      (item) => (item.slug === "drake-ore-pod" ? orePodModel : undefined),
    );

    expect(goods).toEqual([
      {
        label: "Drake Ore Pod",
        item: orePodModel,
        count: 2,
        scu: 32,
        positionId: "position",
      },
      { label: "Gear", scu: 1 },
    ]);
  });

  it("measures an item by the cells it stands on", () => {
    const { goods } = stowedGoods(
      [{ ...orePod, volumeScu: 2 }],
      "Gear",
      () => orePodModel,
    );

    expect(goods[0].scu).toBe(32);
  });

  it("puts a component nothing has a model for with the gear", () => {
    const { goods } = stowedGoods([orePod], "Gear", () => null);

    expect(goods).toEqual([{ label: "Gear", scu: 32 }]);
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

  it("stands an item on the grid as itself", () => {
    const pods = [
      { label: "Drake Ore Pod", item: orePodModel, count: 2, scu: 32 },
    ];

    expect(inventoryLoad(pods, anySize, [hold(8, 2, 2)])).toEqual([
      {
        size: 16,
        quantity: 2,
        item: orePodModel,
        color: goodsColor(0),
        label: "1",
      },
    ]);
  });

  it("draws each of the goods in a colour of its own", () => {
    const load = inventoryLoad(
      [
        { label: "Gold", commodity: "gold", scu: 40 },
        { label: "Drake Ore Pod", item: orePodModel, count: 1, scu: 16 },
      ],
      anySize,
      [],
    );

    expect([
      ...new Set(load.map(({ label, color }) => `${label}:${color}`)),
    ]).toEqual([`1:${goodsColor(0)}`, `2:${goodsColor(1)}`]);
    expect(goodsColor(0)).not.toBe(goodsColor(1));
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

describe("roomHold", () => {
  it("makes a hold of the whole SCU cells a room has", () => {
    const hold = roomHold({ x: 10.5, y: 5, z: 3 })!;

    expect(hold.dimensions).toEqual({ x: 10.5, y: 5, z: 3 });
    expect(hold.capacity).toBe(8 * 4 * 2);
    expect(hold.maxContainerSize.size).toBe(32);
  });

  it("takes no crate larger than the room, turning it only on the floor", () => {
    expect(roomHold({ x: 2.5, y: 10, z: 2.5 })!.maxContainerSize.size).toBe(32);
    expect(roomHold({ x: 10, y: 10, z: 1.25 })!.maxContainerSize.size).toBe(4);
    expect(roomHold({ x: 1.25, y: 1.25, z: 5 })!.maxContainerSize.size).toBe(1);
  });

  it("is none where not even one SCU fits", () => {
    expect(roomHold({ x: 1, y: 10, z: 10 })).toBeUndefined();
    expect(roomHold(null)).toBeUndefined();
  });

  it("is packed like a ship's hold", () => {
    const room = roomHold({ x: 2.5, y: 2.5, z: 1.25 })!;

    expect(
      pieces(inventoryLoad([{ label: "Gold", scu: 4 }], anySize, [room])),
    ).toEqual(["1x4"]);
  });
});

describe("capacityUse", () => {
  const goods = [
    { label: "Gold", scu: 60 },
    { label: "Gear", scu: 20 },
  ];

  it("says how much of it the goods take", () => {
    expect(capacityUse(goods, 100)).toEqual({ used: 80, share: 0.8, over: 0 });
  });

  it("says by how much they go over it", () => {
    expect(capacityUse(goods, 50)).toEqual({ used: 80, share: 1, over: 30 });
  });
});
