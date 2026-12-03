import { describe, expect, it, vi } from "vitest";
import { ref } from "vue";

const routeQuery = ref<Record<string, string>>({});

vi.mock("vue-router", () => ({
  useRoute: () => ({
    get query() {
      return routeQuery.value;
    },
  }),
}));

const { useInventoryStockList } = await import("./useInventoryStockList");

type StockItem = {
  id: string;
  name: string;
  category: string;
  unit: string;
  quality?: number;
  qualityMin?: number;
  qualityMax?: number;
  netQuantity: number;
};

let nextId = 0;

const stock = (
  attributes: Partial<StockItem> & { name: string },
): StockItem => ({
  id: `position-${(nextId += 1)}`,
  category: "commodity",
  unit: "scu",
  netQuantity: 10,
  ...attributes,
});

const namesFor = (items: StockItem[], query: Record<string, string> = {}) => {
  routeQuery.value = query;

  const { stockRecords } = useInventoryStockList(ref(items));

  return stockRecords.value.map((record) => record.name);
};

describe("useInventoryStockList", () => {
  it("keeps every position when nothing is filtered", () => {
    expect(
      namesFor([stock({ name: "Quantanium" }), stock({ name: "Titanium" })]),
    ).toEqual(["Quantanium", "Titanium"]);
  });

  it("filters by name and category", () => {
    const items = [
      stock({ name: "Quantanium" }),
      stock({ name: "Titanium", category: "component" }),
    ];

    expect(namesFor(items, { nameCont: "tita" })).toEqual(["Titanium"]);
    expect(namesFor(items, { categoryEq: "component" })).toEqual(["Titanium"]);
  });

  it("compares a single quality against both bounds", () => {
    const items = [
      stock({ name: "Worn", quality: 200 }),
      stock({ name: "Fresh", quality: 900 }),
    ];

    expect(namesFor(items, { qualityGteq: "500" })).toEqual(["Fresh"]);
    expect(namesFor(items, { qualityLteq: "500" })).toEqual(["Worn"]);
  });

  // Merged inventories report a range rather than one quality, so a position
  // counts as matching whenever its range reaches into the requested window.
  it("keeps a quality range that reaches into the filter", () => {
    const items = [
      stock({ name: "Mixed", qualityMin: 100, qualityMax: 900 }),
      stock({ name: "Poor", qualityMin: 50, qualityMax: 200 }),
    ];

    expect(namesFor(items, { qualityGteq: "500" })).toEqual(["Mixed"]);
    expect(namesFor(items, { qualityLteq: "150" })).toEqual(["Mixed", "Poor"]);
    expect(namesFor(items, { qualityGteq: "300", qualityLteq: "400" })).toEqual(
      ["Mixed"],
    );
  });

  it("does not drop ranged positions when only a minimum is asked for", () => {
    const items = [stock({ name: "Mixed", qualityMin: 0, qualityMax: 1000 })];

    expect(namesFor(items, { qualityGteq: "1" })).toEqual(["Mixed"]);
  });

  // Quality is nullable and the API takes it as null, so a position can carry
  // none at all. It answers neither bound, the way the log view's own filter
  // treats it, rather than reading as a quality of zero.
  it("drops a position with no quality from either bound", () => {
    const items = [
      stock({ name: "Unrated" }),
      stock({ name: "Worn", quality: 200 }),
    ];

    expect(namesFor(items, { qualityGteq: "100" })).toEqual(["Worn"]);
    expect(namesFor(items, { qualityLteq: "500" })).toEqual(["Worn"]);
    expect(namesFor(items)).toEqual(["Unrated", "Worn"]);
  });

  describe("sorting", () => {
    const items = () => [
      stock({ name: "Titanium", category: "component", netQuantity: 5 }),
      stock({ name: "Gold", quality: 786, netQuantity: 0.606 }),
      stock({ name: "agricium", qualityMin: 100, qualityMax: 900 }),
      stock({ name: "Unrated", netQuantity: 12 }),
    ];

    it("keeps the server's order without a sort", () => {
      expect(namesFor(items())).toEqual([
        "Titanium",
        "Gold",
        "agricium",
        "Unrated",
      ]);
    });

    it("sorts by name either way, ignoring case", () => {
      expect(namesFor(items(), { s: "name asc" })).toEqual([
        "agricium",
        "Gold",
        "Titanium",
        "Unrated",
      ]);
      expect(namesFor(items(), { s: "name desc" })).toEqual([
        "Unrated",
        "Titanium",
        "Gold",
        "agricium",
      ]);
    });

    it("sorts by quantity as a number", () => {
      expect(namesFor(items(), { s: "netQuantity desc" })).toEqual([
        "Unrated",
        "agricium",
        "Titanium",
        "Gold",
      ]);
    });

    it("sorts a range by its best grade and keeps ungraded rows last", () => {
      expect(namesFor(items(), { s: "quality desc" })).toEqual([
        "agricium",
        "Gold",
        "Titanium",
        "Unrated",
      ]);
      expect(namesFor(items(), { s: "quality asc" })).toEqual([
        "Gold",
        "agricium",
        "Titanium",
        "Unrated",
      ]);
    });

    it("sorts by category", () => {
      expect(namesFor(items(), { s: "category desc" })[0]).toBe("Titanium");
    });

    it("ignores a field it does not know", () => {
      expect(namesFor(items(), { s: "createdAt asc" })[0]).toBe("Titanium");
    });

    it("applies the filters before sorting", () => {
      expect(
        namesFor(items(), { s: "name desc", categoryEq: "commodity" }),
      ).toEqual(["Unrated", "Gold", "agricium"]);
    });
  });
});
