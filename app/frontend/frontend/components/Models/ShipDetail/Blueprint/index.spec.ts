import { flushPromises, mount } from "@vue/test-utils";
import { createTestingPinia } from "@pinia/testing";
import { VueQueryPlugin } from "@tanstack/vue-query";
import {
  HardpointCategoryEnum,
  type LoadoutSlot,
  type ModelExtended,
} from "@/services/fyApi";

const data = vi.hoisted(() => ({
  preview: undefined as unknown,
  stockSlots: undefined as unknown,
  captures: null as unknown,
  owners: undefined as unknown,
  vehicleLoadouts: undefined as unknown,
}));

const capturer = vi.hoisted(() => ({
  name: "HoloViewer",
  props: ["models"],
  template: "<div />",
  setup(_: unknown, { expose }: { expose: (exposed: object) => void }) {
    expose({ captureBlueprint: () => Promise.resolve(data.captures) });
  },
}));

vi.mock("@/shared/components/HoloViewer/index.vue", () => ({
  default: capturer,
}));

vi.mock("@vueuse/core", async (importOriginal) => ({
  ...(await importOriginal<typeof import("@vueuse/core")>()),
  useResizeObserver: (
    _target: unknown,
    callback: (entries: { contentRect: { width: number } }[]) => void,
  ) => callback([{ contentRect: { width: 1571 } }]),
}));

vi.mock("@/services/fyApi", async (importOriginal) => ({
  ...(await importOriginal<typeof import("@/services/fyApi")>()),
  useModelLoadoutPreview: () => ({ data: computed(() => data.preview) }),
  useModelLoadoutSlots: () => ({ data: computed(() => data.stockSlots) }),
  useModelOwners: () => ({ data: computed(() => data.owners) }),
  useVehicleLoadouts: () => ({ data: computed(() => data.vehicleLoadouts) }),
  useVehicleLoadoutSlots: () => ({ data: ref(undefined) }),
}));

vi.mock("@/shared/composables/useI18n", () => ({
  useI18n: () => ({
    t: (key: string) => key,
    toNumber: (value: number | string) => `${value} m`,
  }),
}));

import Blueprint from "./index.vue";

const view = (name: string) => ({
  largeUrl: `https://example.test/${name}.png`,
});

const model = {
  id: "model-1",
  name: "Galaxy",
  slug: "galaxy",
  media: {
    topViewColored: view("top"),
    portViewColored: view("port"),
    frontViewColored: view("front"),
    rearViewColored: view("rear"),
  },
  metrics: {
    length: 119.8,
    beam: 62.5,
    height: 20.8,
    fleetchartOffsetLength: 119.8,
  },
} as unknown as ModelExtended;

const part = { id: "part", name: "Part", slug: "part" };

const slot = (
  name: string,
  category: HardpointCategoryEnum,
  slots: LoadoutSlot[] = [],
) =>
  ({
    name,
    hardpointId: `hp-${name}`,
    category,
    types: [],
    editable: true,
    stock: part,
    slots,
  }) as LoadoutSlot;

const mountBlueprint = async (renderable: boolean, signedIn = false) => {
  const wrapper = mount(Blueprint, {
    props: { model, renderable },
    global: {
      plugins: [
        createTestingPinia({
          initialState: { session: { authenticated: signedIn } },
        }),
        VueQueryPlugin,
      ],
      stubs: { HoloViewer: capturer },
    },
  });
  await flushPromises();
  await flushPromises();

  return wrapper;
};

beforeEach(() => {
  data.owners = undefined;
  data.vehicleLoadouts = undefined;
  data.preview = undefined;
  data.stockSlots = undefined;
  data.captures = null;
});

describe("ShipDetailBlueprint", () => {
  it("draws the fleetchart views without toggles when nothing renders", async () => {
    const wrapper = await mountBlueprint(false);

    expect(
      ["top", "side", "front", "rear"].map((key) =>
        wrapper.find(`[data-test='ship-blueprint-view-${key}']`).exists(),
      ),
    ).toEqual([true, true, true, true]);
    expect(
      wrapper
        .find("[data-test='ship-blueprint-view-top'] img")
        .attributes("src"),
    ).toBe("https://example.test/top.png");
    expect(wrapper.find("[data-test='ship-blueprint-controls']").exists()).toBe(
      false,
    );
    expect(wrapper.text()).toContain("labels.shipDetail.sourceFleetchart");
  });

  describe("rendered from the 3D model", () => {
    beforeEach(() => {
      data.preview = {
        holoHull: { url: "https://example.test/hull.glb" },
        ports: [],
        items: [],
        moduleHulls: [],
        servicingAreas: [],
        cargoGrids: [],
        doors: [],
      };
      data.stockSlots = [
        slot("turret", HardpointCategoryEnum.TURRET, [
          slot("gun_left", HardpointCategoryEnum.WEAPONS),
          slot("gun_right", HardpointCategoryEnum.WEAPONS),
        ]),
        slot("thruster", HardpointCategoryEnum.MAIN_THRUSTERS),
      ];
      data.captures = Object.fromEntries(
        ["top", "side", "front", "rear"].map((key) => [
          key,
          { url: `data:image/png;base64,${key}` },
        ]),
      );
    });

    it("shows the captured views", async () => {
      const wrapper = await mountBlueprint(true);

      expect(
        wrapper
          .find("[data-test='ship-blueprint-view-top'] img")
          .attributes("src"),
      ).toBe("data:image/png;base64,top");
      expect(wrapper.text()).toContain("labels.shipDetail.sourceHolo");
    });

    it("keeps the stock drawing and its controls for a vehicle without a loadout of ours", async () => {
      data.owners = { vehicles: [{ id: "vehicle-1", name: "Wanderer" }] };
      data.vehicleLoadouts = [];

      const wrapper = await mountBlueprint(true, true);
      const select = wrapper.find("[data-test='ship-blueprint-loadout']");

      await select.setValue("vehicle-1");
      await flushPromises();

      expect(
        wrapper.find("[data-test='ship-blueprint-controls']").exists(),
      ).toBe(true);
      expect(
        wrapper
          .find("[data-test='ship-blueprint-view-top'] img")
          .attributes("src"),
      ).toBe("data:image/png;base64,top");
      expect(
        (
          wrapper.find("[data-test='ship-blueprint-loadout']")
            .element as HTMLSelectElement
        ).value,
      ).toBe("vehicle-1");
    });

    it("offers the stock loadout alone to a reader without the ship", async () => {
      const wrapper = await mountBlueprint(true);
      const select = wrapper.find("[data-test='ship-blueprint-loadout']");

      expect(select.attributes("disabled")).toBeDefined();
      expect(select.findAll("option")).toHaveLength(1);
    });

    it("keeps the fleetchart views when the capture fails", async () => {
      data.captures = null;

      const wrapper = await mountBlueprint(true);

      expect(
        wrapper
          .find("[data-test='ship-blueprint-view-top'] img")
          .attributes("src"),
      ).toBe("https://example.test/top.png");
      expect(
        wrapper.find("[data-test='ship-blueprint-controls']").exists(),
      ).toBe(false);
    });
  });
});
