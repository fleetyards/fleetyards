import { describe, expect, it } from "vitest";

import type { HangarInventoryStockItem } from "@/services/fyApi";
import { inventoryStockCsv } from "./inventoryStockCsv";

const HEADER =
  "name,category,quantity,unit,quality_min,quality_max,inventory,ship";

const stock = (
  overrides: Partial<HangarInventoryStockItem> = {},
): HangarInventoryStockItem => ({
  id: "1",
  name: "Quantanium",
  category: "commodity",
  unit: "scu",
  netQuantity: 100,
  ...overrides,
});

describe("inventoryStockCsv", () => {
  it("writes one row per position, with where it is stored", () => {
    const csv = inventoryStockCsv([
      stock({
        qualityMin: 400,
        qualityMax: 900,
        inventory: { name: "Cargo", slug: "cargo", vehicleName: "Ironclad" },
      }),
      stock({
        id: "2",
        name: "Medical Supplies",
        category: "consumable",
        unit: "units",
        netQuantity: 2.5,
        inventory: { name: "Home, Lorville", slug: "home-lorville" },
      }),
    ]);

    expect(csv.split("\r\n")).toEqual([
      HEADER,
      "Quantanium,commodity,100,scu,400,900,Cargo,Ironclad",
      'Medical Supplies,consumable,2.5,units,,,"Home, Lorville",',
    ]);
  });

  it("repeats a single quality as both ends of the range", () => {
    expect(inventoryStockCsv([stock({ quality: 750 })])).toContain(
      "scu,750,750,",
    );
  });
});
