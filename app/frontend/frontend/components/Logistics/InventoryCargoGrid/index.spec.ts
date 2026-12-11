import { flushPromises } from "@vue/test-utils";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { ref } from "vue";
import type { InventoryStockRecord } from "@/frontend/types/logistics";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import Component from "./index.vue";

const { model, modules } = vi.hoisted(() => ({
  model: { value: undefined as unknown },
  modules: { value: undefined as unknown },
}));

vi.mock("@/services/fyApi", async (importOriginal) => ({
  ...(await importOriginal<Record<string, unknown>>()),
  useModel: () => ({
    data: ref(model.value),
    isLoading: ref(false),
    isPlaceholderData: ref(false),
  }),
  useModelModules: () => ({ data: ref(modules.value) }),
  useCommodities: () => ({ data: ref(), isLoading: ref(false) }),
}));

vi.mock("@/frontend/components/CargoGridViewer/index.vue", () => ({
  __esModule: true,
  default: {
    name: "CargoGridViewer",
    props: ["cargoHolds", "containerRequests"],
    template: "<div />",
  },
}));

const hold = (name: string) => ({
  name,
  dimensions: { x: 10, y: 2.5, z: 2.5 },
  capacity: 32,
  maxContainerSize: { size: 32 },
  limits: {},
});

const gold: InventoryStockRecord = {
  id: "gold",
  name: "Gold",
  category: "commodity",
  unit: "scu",
  netQuantity: 32,
  volumeScu: 32,
  item: { type: "Commodity", slug: "gold" },
};

const mountWith = async (props: InstanceType<typeof Component>["$props"]) => {
  const wrapper = await mountWithDefaults(Component, { props });
  await vi.dynamicImportSettled();
  await flushPromises();

  return wrapper;
};

describe("InventoryCargoGrid", () => {
  beforeEach(() => {
    model.value = undefined;
    modules.value = undefined;
  });

  it("hands what is in store to the viewer without a hold", async () => {
    const wrapper = await mountWith({ records: [gold] });
    const viewer = wrapper.findComponent({ name: "CargoGridViewer" });

    expect(viewer.props("cargoHolds")).toEqual([]);
    expect(viewer.props("containerRequests")).toEqual([
      { size: 32, quantity: 1, commodity: "gold", label: "1" },
    ]);
  });

  it("puts a ship's into its hold and the modules fitted to it", async () => {
    model.value = { slug: "ship", name: "Ship", cargoHolds: [hold("hull")] };
    modules.value = {
      items: [
        { id: "fitted", slug: "fitted", cargoHolds: [hold("fitted")] },
        { id: "other", slug: "other", cargoHolds: [hold("other")] },
      ],
    };

    const wrapper = await mountWith({
      records: [gold],
      shipSlug: "ship",
      moduleIds: ["fitted"],
    });

    expect(
      wrapper
        .findComponent({ name: "CargoGridViewer" })
        .props("cargoHolds")
        .map(({ name }: { name: string }) => name),
    ).toEqual(["hull", "fitted"]);
  });

  it("says so where nothing has a size", async () => {
    const wrapper = await mountWith({
      records: [{ ...gold, volumeScu: null }],
    });

    expect(wrapper.findComponent({ name: "CargoGridViewer" }).exists()).toBe(
      false,
    );
    expect(
      wrapper.find("[data-test='inventory-cargo-grid-empty']").exists(),
    ).toBe(true);
    expect(
      wrapper.find("[data-test='inventory-cargo-grid-unmeasured']").exists(),
    ).toBe(true);
  });
});
