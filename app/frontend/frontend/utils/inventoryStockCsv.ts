import type { HangarInventoryStockItem } from "@/services/fyApi";
import { toCsv, type CsvRow } from "@/shared/utils/Csv";

// The first four are the columns the inventory import reads, so they stay
// untranslated and an exported file can be imported again.
const HEADERS = [
  "name",
  "category",
  "quantity",
  "unit",
  "quality_min",
  "quality_max",
  "inventory",
  "ship",
];

const stockRow = (item: HangarInventoryStockItem): CsvRow => [
  item.name,
  item.category,
  Number(item.netQuantity),
  item.unit,
  item.qualityMin ?? item.quality,
  item.qualityMax ?? item.quality,
  item.inventory?.name,
  item.inventory?.vehicleName,
];

export const inventoryStockCsv = (stock: HangarInventoryStockItem[]): string =>
  toCsv([HEADERS, ...stock.map(stockRow)]);
