import { config, flushPromises, mount } from "@vue/test-utils";
import { createTestingPinia } from "@pinia/testing";
import { VueQueryPlugin } from "@tanstack/vue-query";
import { createMemoryHistory, createRouter } from "vue-router";
import type { ModelExtended } from "@/services/fyApi";

const device = vi.hoisted(() => ({
  phone: false,
  lowPower: false,
  holoPhone: false,
}));

const card = vi.hoisted(() => ({
  arrival: undefined as
    | { model: { slug: string }; picture: string }
    | undefined,
}));

vi.mock("@/frontend/composables/useShipArrival", async (original) => ({
  ...(await original<typeof import("@/frontend/composables/useShipArrival")>()),
  useShipArrival: () => ({ arrival: computed(() => card.arrival) }),
}));

const holoViewerStub = vi.hoisted(() => ({
  name: "HoloViewer",
  props: ["models"],
  emits: ["loaded", "unavailable"],
  template: "<div />",
}));

vi.mock("@/shared/components/HoloViewer/index.vue", () => ({
  default: holoViewerStub,
}));

vi.mock("@/shared/composables/useMobile", () => ({
  useMobile: () => computed(() => device.phone),
}));

vi.mock("@/shared/composables/useLowPowerDevice", () => ({
  isLowPowerDevice: () => device.lowPower,
  useLowPowerDevice: () => computed(() => device.lowPower),
}));

vi.mock("@/frontend/composables/useFeatures", () => ({
  useFeatures: () => ({ isFeatureEnabled: () => device.holoPhone }),
}));

vi.mock("@/shared/composables/useI18n", () => ({
  useI18n: () => ({ t: (key: string) => key }),
}));

import { useComlink } from "@/shared/composables/useComlink";
import ShipDetail from "./index.vue";

const model = {
  id: "model-1",
  name: "Galaxy",
  slug: "galaxy",
  media: {
    holo: { url: "https://example.test/holo.glb", size: 60 },
    angledViewColored: { largeUrl: "https://example.test/angled.png" },
    storeImage: { largeUrl: "https://example.test/store.jpg" },
  },
  metrics: { length: 119.8, beam: 62.5, height: 20.8 },
  manufacturer: { id: "m", name: "RSI", slug: "rsi" },
} as unknown as ModelExtended;

const mountDetail = async (props: Partial<{ model: ModelExtended }> = {}) => {
  const router = createRouter({
    history: createMemoryHistory(),
    routes: [
      {
        path: "/ships/:slug/",
        name: "ship",
        component: { template: "<div />" },
      },
      {
        path: "/ships/:slug/viewer/",
        name: "ship-viewer",
        component: { template: "<div />" },
      },
    ],
  });
  await router.push(`/ships/${model.slug}/`);
  await router.isReady();

  const wrapper = mount(ShipDetail, {
    props: { model, ...props },
    shallow: true,
    global: {
      plugins: [createTestingPinia(), VueQueryPlugin, router],
      directives: { Tooltip: {} },
      stubs: { HoloViewer: holoViewerStub },
    },
  });
  await flushPromises();

  return wrapper;
};

beforeAll(() => {
  config.global.renderStubDefaultSlot = true;
});

afterAll(() => {
  config.global.renderStubDefaultSlot = false;
});

beforeEach(() => {
  device.phone = false;
  device.lowPower = false;
  device.holoPhone = false;
  card.arrival = undefined;
});

afterEach(() => {
  vi.restoreAllMocks();
});

describe("ShipDetail", () => {
  it("lays out every part of the page", async () => {
    const wrapper = await mountDetail();

    [
      "ShipDetailHeader",
      "ShipDetailActions",
      "ShipDetailFigureStrip",
      "ShipDetailBlueprint",
    ].forEach((name) => {
      expect(wrapper.findComponent({ name }).exists(), name).toBe(true);
    });
    expect(wrapper.find("#ship-detail-performance").exists()).toBe(true);
    const hardpoints = wrapper.findComponent({ name: "Hardpoints" });
    expect(hardpoints.props("summaryTarget")).toBe("#ship-detail-performance");
    expect(hardpoints.props("crewPositions")).toBe(true);
    expect(hardpoints.props("inventory")).toBe(true);
    expect(hardpoints.props("landingServices")).toBe(true);
  });

  const holoPaths = (wrapper: Awaited<ReturnType<typeof mountDetail>>) =>
    wrapper
      .findAllComponents({ name: "HoloViewer" })
      .map((viewer) => viewer.props("models")[0].path);

  const stills = (wrapper: Awaited<ReturnType<typeof mountDetail>>) =>
    wrapper
      .findAllComponents({ name: "LazyImage" })
      .map((image) => image.props("src"));

  it("puts the 3D model on the stage of a ship that has one", async () => {
    const wrapper = await mountDetail();

    expect(holoPaths(wrapper)).toEqual(["https://example.test/holo.glb"]);
    expect(wrapper.find("[data-test='ship-detail-holo-toggle']").exists()).toBe(
      true,
    );
  });

  const ARRIVAL_PICTURE = "[data-test='ship-detail-arrival-picture']";

  it("keeps the card's picture behind the 3D model until that shows", async () => {
    card.arrival = { model: { slug: "galaxy" }, picture: "/card.webp" };
    const wrapper = await mountDetail();

    expect(wrapper.find(ARRIVAL_PICTURE).attributes("src")).toBe("/card.webp");

    wrapper.findComponent({ name: "HoloViewer" }).vm.$emit("loaded");
    await flushPromises();

    expect(wrapper.find(ARRIVAL_PICTURE).exists()).toBe(false);
  });

  it("drops the card's picture where the 3D model cannot show", async () => {
    card.arrival = { model: { slug: "galaxy" }, picture: "/card.webp" };
    const wrapper = await mountDetail();

    wrapper.findComponent({ name: "HoloViewer" }).vm.$emit("unavailable");
    await flushPromises();

    expect(wrapper.find(ARRIVAL_PICTURE).exists()).toBe(false);
  });

  it("keeps the card's picture over a phone's still until that shows", async () => {
    device.phone = true;
    card.arrival = { model: { slug: "galaxy" }, picture: "/card.webp" };
    const wrapper = await mountDetail();

    expect(wrapper.find(ARRIVAL_PICTURE).exists()).toBe(true);

    wrapper.findComponent({ name: "LazyImage" }).vm.$emit("loaded");
    await flushPromises();

    expect(wrapper.find(ARRIVAL_PICTURE).exists()).toBe(false);
  });

  it("has no card's picture where another ship's card was clicked", async () => {
    card.arrival = { model: { slug: "idris-p" }, picture: "/card.webp" };

    const wrapper = await mountDetail();

    expect(wrapper.find(ARRIVAL_PICTURE).exists()).toBe(false);
  });

  it("shows the store image once the 3D model is switched off", async () => {
    const wrapper = await mountDetail();

    await wrapper
      .find("[data-test='ship-detail-holo-toggle']")
      .trigger("click");

    expect(holoPaths(wrapper)).toEqual([]);
    expect(stills(wrapper)).toEqual(["https://example.test/store.jpg"]);
  });

  it("shows the angled view where there is no 3D model", async () => {
    const wrapper = await mountDetail({
      model: {
        ...model,
        media: { ...model.media, holo: undefined },
      } as unknown as ModelExtended,
    });

    expect(holoPaths(wrapper)).toEqual([]);
    expect(wrapper.find("[data-test='ship-detail-holo-toggle']").exists()).toBe(
      false,
    );
    expect(stills(wrapper)).toEqual(["https://example.test/angled.png"]);
  });

  it("starts a holo too large for the device switched off", async () => {
    device.lowPower = true;

    const wrapper = await mountDetail({
      model: {
        ...model,
        media: {
          ...model.media,
          holo: { url: "https://example.test/holo.glb", size: 60_000_000 },
        },
      } as unknown as ModelExtended,
    });

    expect(holoPaths(wrapper)).toEqual([]);
    expect(wrapper.find("[data-test='ship-detail-holo-toggle']").exists()).toBe(
      true,
    );
  });

  it("keeps a phone without the phone holo on a still", async () => {
    device.phone = true;
    device.lowPower = true;

    const wrapper = await mountDetail();

    expect(holoPaths(wrapper)).toEqual([]);
    expect(wrapper.find("[data-test='ship-detail-holo-toggle']").exists()).toBe(
      false,
    );
  });

  it("shows a phone the store image and opens its 3D model full screen", async () => {
    device.phone = true;
    device.holoPhone = true;
    const emit = vi.spyOn(useComlink(), "emit");

    const wrapper = await mountDetail();

    expect(holoPaths(wrapper)).toEqual([]);
    expect(stills(wrapper)).toEqual(["https://example.test/store.jpg"]);

    await wrapper
      .find("[data-test='ship-detail-holo-toggle']")
      .trigger("click");

    expect(emit).toHaveBeenCalledWith(
      "open-modal",
      expect.objectContaining({
        fullscreen: true,
        props: expect.objectContaining({ model }),
      }),
    );
    expect(holoPaths(wrapper)).toEqual([]);
  });

  it("shows a phone the angled view of a ship without a store image", async () => {
    device.phone = true;

    const wrapper = await mountDetail({
      model: {
        ...model,
        media: { ...model.media, storeImage: undefined },
      } as unknown as ModelExtended,
    });

    expect(stills(wrapper)).toEqual(["https://example.test/angled.png"]);
  });

  it("leaves the holds to the summary only while it shows", async () => {
    const wrapper = await mountDetail();
    const strip = () =>
      wrapper.findComponent({ name: "ShipDetailFigureStrip" });

    expect(strip().props("summarized")).toBe(false);

    wrapper
      .findComponent({ name: "Hardpoints" })
      .vm.$emit("update:summaryShown", true);
    await flushPromises();

    expect(strip().props("summarized")).toBe(true);
  });
});
