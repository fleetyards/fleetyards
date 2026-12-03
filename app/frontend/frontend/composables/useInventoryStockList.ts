import type { Ref } from "vue";
import type { InventoryStockRecord } from "@/frontend/types/logistics";

/**
 * The stock endpoints carry a position id to key rows on, but still take no
 * filter or sort parameters, so both are derived from the current route query
 * here.
 */
export const useInventoryStockList = (
  stockData: Ref<InventoryStockRecord[] | undefined>,
) => {
  const route = useRoute();

  const stockRecords = computed<InventoryStockRecord[]>(
    () => stockData.value ?? [],
  );

  const filteredStockRecords = computed<InventoryStockRecord[]>(() => {
    const nameFilter = (route.query.nameCont as string)?.toLowerCase();
    const categoryFilter = route.query.categoryEq as string;
    const qualityMin = route.query.qualityGteq
      ? Number(route.query.qualityGteq)
      : undefined;
    const qualityMax = route.query.qualityLteq
      ? Number(route.query.qualityLteq)
      : undefined;

    return stockRecords.value.filter((item) => {
      if (nameFilter && !item.name.toLowerCase().includes(nameFilter)) {
        return false;
      }
      if (categoryFilter && item.category !== categoryFilter) {
        return false;
      }
      if (qualityMin !== undefined || qualityMax !== undefined) {
        // Rows from the merged endpoints carry a range rather than a single
        // quality, so a filter keeps every row whose range reaches into it.
        const highest = item.qualityMax ?? item.quality;
        const lowest = item.qualityMin ?? item.quality;

        // Entries may carry no quality at all, and a row aggregated from only
        // those has nothing to compare against. Reading the absent value as 0
        // would answer both bounds - below every minimum, under every maximum.
        // The log view drops such rows, ransack comparing against NULL, so the
        // same filter must not leave them standing here.
        if (highest == null || lowest == null) {
          return false;
        }
        if (qualityMin !== undefined && highest < qualityMin) {
          return false;
        }
        if (qualityMax !== undefined && lowest > qualityMax) {
          return false;
        }
      }
      return true;
    });
  });

  const sortedStockRecords = computed<InventoryStockRecord[]>(() => {
    const [field, direction] = String(route.query.s || "").split(" ");
    const compare = field ? STOCK_COMPARATORS[field] : undefined;

    if (!compare) {
      return filteredStockRecords.value;
    }

    const sign = direction === "desc" ? -1 : 1;

    return [...filteredStockRecords.value].sort((a, b) => {
      // Rows with nothing to compare stay at the bottom whichever way the
      // column is sorted, rather than jumping from the top to the bottom.
      const missingA = compare.value(a) == null;
      const missingB = compare.value(b) == null;

      if (missingA || missingB) {
        return Number(missingA) - Number(missingB);
      }

      return sign * compare.compare(a, b);
    });
  });

  return {
    stockRecords: sortedStockRecords,
  };
};

type StockComparator = {
  value: (record: InventoryStockRecord) => string | number | null | undefined;
  compare: (a: InventoryStockRecord, b: InventoryStockRecord) => number;
};

const byText = (
  value: (record: InventoryStockRecord) => string | null | undefined,
): StockComparator => ({
  value,
  compare: (a, b) =>
    String(value(a)).localeCompare(String(value(b)), undefined, {
      sensitivity: "base",
      numeric: true,
    }),
});

const byNumber = (
  value: (record: InventoryStockRecord) => number | null | undefined,
): StockComparator => ({
  value,
  compare: (a, b) => Number(value(a)) - Number(value(b)),
});

// Keyed by the `s` field the table headers write. A merged row carries a
// quality range rather than one grade, and sorts by its best.
const STOCK_COMPARATORS: Record<string, StockComparator> = {
  name: byText((record) => record.name),
  category: byText((record) => record.category),
  quality: byNumber((record) => record.quality ?? record.qualityMax),
  netQuantity: byNumber((record) => Number(record.netQuantity)),
};
