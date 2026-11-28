import { config, flushPromises, mount } from "@vue/test-utils";
import { createTestingPinia } from "@pinia/testing";
import { VueQueryPlugin } from "@tanstack/vue-query";
import { createMemoryHistory, createRouter } from "vue-router";
import type { ModelExtended } from "@/services/fyApi";

const device = vi.hoisted(() => ({ phone: false, lowPower: false }));

const holoViewerStub = vi.hoisted(() => ({
  name: "HoloViewer",
  props: ["models"],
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
  useFeatures: () => ({ isFeatureEnabled: () => false }),
}));

vi.mock("@/shared/composables/useI18n", () => ({
  useI18n: () => ({ t: (key: string) => key }),
}));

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
});

describe("ShipDetail", () => {
  it("lays out every part of the page", async () => {
    const wrapper = await mountDetail();

    [
      "ShipDetailHeader",
      "ShipDetailActions",
      "ShipDetailFigureStrip",
      "ShipDetailBlueprint",
      "ShipDetailServices",
      "CrewPositions",
    ].forEach((name) => {
      expect(wrapper.findComponent({ name }).exists(), name).toBe(true);
    });
    expect(wrapper.find("#ship-detail-performance").exists()).toBe(true);
    expect(
      wrapper.findComponent({ name: "Hardpoints" }).props("summaryTarget"),
    ).toBe("#ship-detail-performance");
  });

  it("puts the 3D model on the stage of a ship that has one", async () => {
    const wrapper = await mountDetail();

    expect(
      wrapper
        .findAllComponents({ name: "HoloViewer" })
        .map((viewer) => viewer.props("models")[0].path),
    ).toEqual(["https://example.test/holo.glb"]);
    expect(
      wrapper.find("[data-test='ship-detail-stage-view-holo']").exists(),
    ).toBe(true);
    expect(
      wrapper.find("[data-test='ship-detail-stage-view-store']").exists(),
    ).toBe(true);
  });

  it("shows the angled view where there is no 3D model", async () => {
    const wrapper = await mountDetail({
      model: {
        ...model,
        media: { ...model.media, holo: undefined },
      } as unknown as ModelExtended,
    });

    expect(wrapper.findComponent({ name: "HoloViewer" }).exists()).toBe(false);
    expect(
      wrapper.find("[data-test='ship-detail-stage-view-angled']").exists(),
    ).toBe(true);
    expect(
      wrapper
        .findAllComponents({ name: "LazyImage" })
        .map((image) => image.props("src")),
    ).toEqual(["https://example.test/angled.png"]);
  });

  it("keeps a phone without the phone holo on a still", async () => {
    device.phone = true;
    device.lowPower = true;

    const wrapper = await mountDetail();

    expect(wrapper.findComponent({ name: "HoloViewer" }).exists()).toBe(false);
    expect(
      wrapper.find("[data-test='ship-detail-stage-view-holo']").exists(),
    ).toBe(false);
    expect(
      wrapper
        .findComponent({ name: "ShipDetailBlueprint" })
        .props("renderable"),
    ).toBe(false);
  });

  it("offers the angled still beside a holo too large to start on", async () => {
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

    expect(wrapper.findComponent({ name: "HoloViewer" }).exists()).toBe(false);
    expect(
      ["holo", "angled", "store"].map((view) =>
        wrapper.find(`[data-test='ship-detail-stage-view-${view}']`).exists(),
      ),
    ).toEqual([true, true, true]);
  });

  it("switches the stage to the store image", async () => {
    const wrapper = await mountDetail();

    await wrapper
      .find("[data-test='ship-detail-stage-view-store']")
      .trigger("click");

    expect(wrapper.findComponent({ name: "HoloViewer" }).exists()).toBe(false);
    expect(
      wrapper
        .findAllComponents({ name: "LazyImage" })
        .map((image) => image.props("src")),
    ).toEqual(["https://example.test/store.jpg"]);
  });

  it("lights up the hardpoint rows the blueprint marks", async () => {
    const wrapper = await mountDetail();

    wrapper
      .findComponent({ name: "ShipDetailBlueprint" })
      .vm.$emit("update:highlighted", new Set(["hp-1"]));
    await flushPromises();

    expect(
      wrapper.findComponent({ name: "Hardpoints" }).props("highlighted"),
    ).toEqual(new Set(["hp-1"]));
  });
});
