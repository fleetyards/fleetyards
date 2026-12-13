import { flushPromises } from "@vue/test-utils";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { ref } from "vue";
import type { InventoryStockRecord } from "@/frontend/types/logistics";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { goodsColor } from "@/frontend/components/CargoGridViewer/constants";
import Component from "./index.vue";

const { model, modules } = vi.hoisted(() => ({
  model: { value: undefined as unknown },
  modules: { value: undefined as unknown },
}));

const lowPower = ref(false);

vi.mock("@/shared/composables/useLowPowerDevice", () => ({
  useLowPowerDevice: () => lowPower,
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
  component: vi.fn().mockResolvedValue({
    name: "Drake Ore Pod",
    gridCells: { x: 4, y: 2, z: 2 },
    media: { holoTextured: { url: "ore-pod.glb" } },
  }),
}));

vi.mock("@/frontend/components/CargoGridViewer/index.vue", () => ({
  __esModule: true,
  default: {
    name: "CargoGridViewer",
    props: ["cargoHolds", "containerRequests", "placements", "arrangeable"],
    emits: ["arrange"],
    template: "<div><slot name='details' /></div>",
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
    lowPower.value = false;
  });

  it("hands what is in store to the viewer without a hold", async () => {
    const wrapper = await mountWith({ records: [gold] });
    const viewer = wrapper.findComponent({ name: "CargoGridViewer" });

    expect(viewer.props("containerRequests")[0].color).toBeUndefined();
    expect(viewer.props("cargoHolds")).toEqual([]);
    expect(viewer.props("containerRequests")).toEqual([
      {
        size: 32,
        quantity: 1,
        commodity: "gold",
        label: "1",
        positionId: "gold",
      },
    ]);
  });

  it("has a weak device draw each of the goods in its colour", async () => {
    lowPower.value = true;
    const wrapper = await mountWith({ records: [gold] });

    expect(
      wrapper
        .findComponent({ name: "CargoGridViewer" })
        .props("containerRequests")
        .map(({ color }: { color?: string }) => color),
    ).toEqual([goodsColor(0)]);
  });

  it("draws an ore pod in store as the pod itself", async () => {
    const wrapper = await mountWith({
      records: [
        {
          id: "pod",
          name: "Drake Ore Pod",
          category: "component",
          unit: "units",
          netQuantity: 1,
          volumeScu: 16,
          item: { type: "Component", slug: "drake-ore-pod" },
        },
      ],
    });
    const viewer = wrapper.findComponent({ name: "CargoGridViewer" });

    expect(viewer.props("containerRequests")).toEqual([
      {
        size: 16,
        quantity: 1,
        label: "1",
        positionId: "pod",
        item: {
          id: "component/drake-ore-pod",
          name: "Drake Ore Pod",
          cells: { x: 4, y: 2, z: 2 },
          modelUrl: "ore-pod.glb",
          frameUrl: undefined,
        },
      },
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

  it("packs an inventory into the room it is kept in", async () => {
    const wrapper = await mountWith({
      records: [gold],
      dimensions: { x: 10, y: 5, z: 2.5 },
    });
    const [room] = wrapper
      .findComponent({ name: "CargoGridViewer" })
      .props("cargoHolds");

    expect(room.dimensions).toEqual({ x: 10, y: 5, z: 2.5 });
    expect(room.capacity).toBe(64);
    expect(
      wrapper
        .find(
          "[data-test='inventory-cargo-grid-goods'] .inventory-cargo-grid__mark",
        )
        .exists(),
    ).toBe(false);
  });

  it("colours each of the goods' mark as a weak device draws it", async () => {
    lowPower.value = true;
    const wrapper = await mountWith({ records: [gold] });
    const mark = wrapper.find(
      "[data-test='inventory-cargo-grid-goods'] .inventory-cargo-grid__mark",
    );

    expect(mark.attributes("style")).toContain("background-color");
    expect(wrapper.find(".inventory-cargo-grid__swatch").exists()).toBe(false);
  });

  it("marks the goods packed into a hold with a swatch on a weak device", async () => {
    lowPower.value = true;
    const wrapper = await mountWith({
      records: [gold],
      dimensions: { x: 10, y: 5, z: 2.5 },
    });

    expect(
      wrapper
        .find(
          "[data-test='inventory-cargo-grid-goods'] .inventory-cargo-grid__swatch",
        )
        .attributes("style"),
    ).toContain("background-color");
  });

  it("colours nothing where the goods are drawn as models", async () => {
    const wrapper = await mountWith({ records: [gold] });

    expect(wrapper.find(".inventory-cargo-grid__swatch").exists()).toBe(false);
    expect(
      wrapper.find(".inventory-cargo-grid__mark").attributes("style"),
    ).toBeUndefined();
  });

  it("shows how much of what it holds is used", async () => {
    const wrapper = await mountWith({ records: [gold], capacityScu: 128 });
    const use = wrapper.find("[data-test='inventory-cargo-grid-use']");

    expect(use.text()).toContain("32");
    expect(use.text()).toContain("128");
    expect(use.classes()).not.toContain("inventory-cargo-grid__use--over");
  });

  it("marks an inventory holding more than it says it takes", async () => {
    const wrapper = await mountWith({ records: [gold], capacityScu: 20 });

    expect(
      wrapper.find("[data-test='inventory-cargo-grid-use']").classes(),
    ).toContain("inventory-cargo-grid__use--over");
  });

  it("leaves a ship's inventory to its hold", async () => {
    model.value = { slug: "ship", name: "Ship", cargoHolds: [hold("hull")] };
    modules.value = { items: [] };

    const wrapper = await mountWith({
      records: [gold],
      shipSlug: "ship",
      capacityScu: 20,
      dimensions: { x: 100, y: 100, z: 100 },
    });

    expect(
      wrapper
        .findComponent({ name: "CargoGridViewer" })
        .props("cargoHolds")
        .map(({ name }: { name: string }) => name),
    ).toEqual(["hull"]);
    expect(
      wrapper.find("[data-test='inventory-cargo-grid-use']").exists(),
    ).toBe(false);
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

  it("hands the viewer each position's placements once, whatever its lots", async () => {
    const placement = {
      hold: "||8x2x2|0",
      x: 0,
      y: 0,
      z: 0,
      rotated: false,
      size: 32,
    };
    const wrapper = await mountWith({
      records: [
        { ...gold, quality: 400, placements: [placement] },
        { ...gold, quality: 900, placements: [placement] },
      ],
      save: vi.fn(),
    });
    const viewer = wrapper.findComponent({ name: "CargoGridViewer" });

    expect(viewer.props("arrangeable")).toBe(true);
    expect(viewer.props("placements")).toEqual([
      { ...placement, positionId: "gold" },
    ]);
  });

  it("lets nothing be moved without a way to save it", async () => {
    const wrapper = await mountWith({ records: [gold] });

    expect(
      wrapper.findComponent({ name: "CargoGridViewer" }).props("arrangeable"),
    ).toBe(false);
  });

  const moved = [
    {
      positionId: "gold",
      hold: "||8x2x2|0",
      x: 0,
      y: 0,
      z: 0,
      rotated: false,
      size: 32,
    },
  ];

  it("shows a new arrangement while it is saved, for the positions shown", async () => {
    let settle = () => {};
    const save = vi.fn(
      () =>
        new Promise<void>((resolve) => {
          settle = resolve;
        }),
    );
    const wrapper = await mountWith({ records: [gold], save });
    const viewer = wrapper.findComponent({ name: "CargoGridViewer" });

    viewer.vm.$emit("arrange", moved);
    await flushPromises();

    expect(save).toHaveBeenCalledWith({
      positionIds: ["gold"],
      placements: moved,
    });
    expect(viewer.props("placements")).toEqual(moved);

    settle();
    await flushPromises();

    expect(viewer.props("placements")).toEqual([]);
  });

  it("goes back to what is stored where the save fails", async () => {
    const save = vi.fn().mockRejectedValue(new Error("refused"));
    const wrapper = await mountWith({ records: [gold], save });
    const viewer = wrapper.findComponent({ name: "CargoGridViewer" });

    viewer.vm.$emit("arrange", moved);
    await flushPromises();

    expect(viewer.props("placements")).toEqual([]);
  });
});
