import { flushPromises, mount, RouterLinkStub } from "@vue/test-utils";
import type { ModelExtended } from "@/services/fyApi";

vi.mock("@vueuse/core", async (importOriginal) => ({
  ...(await importOriginal<typeof import("@vueuse/core")>()),
  useResizeObserver: (
    _target: unknown,
    callback: (entries: { contentRect: { width: number } }[]) => void,
  ) => callback([{ contentRect: { width: 1571 } }]),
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

const mountBlueprint = (
  media: Record<string, unknown> = model.media as unknown as Record<
    string,
    unknown
  >,
  states: string[] = [],
) =>
  mount(Blueprint, {
    props: {
      model: { ...model, media } as unknown as ModelExtended,
      states: states as never,
    },
    global: { stubs: { RouterLink: RouterLinkStub } },
  });

const drawn = (wrapper: ReturnType<typeof mountBlueprint>) =>
  ["top", "side", "front", "rear"].filter((key) =>
    wrapper.find(`[data-test='ship-blueprint-view-${key}']`).exists(),
  );

afterEach(() => {
  vi.unstubAllGlobals();
});

describe("ShipDetailBlueprint", () => {
  it("draws every fleetchart view at one scale", () => {
    const wrapper = mountBlueprint();

    expect(drawn(wrapper)).toEqual(["top", "side", "front", "rear"]);
    expect(
      wrapper
        .find("[data-test='ship-blueprint-view-top'] img")
        .attributes("src"),
    ).toBe("https://example.test/top.png");
    expect(wrapper.text()).toContain("labels.shipDetail.scale");
    expect(wrapper.findComponent(RouterLinkStub).props("to")).toEqual({
      name: "ship-views",
      params: { slug: "galaxy" },
    });
  });

  it("leaves out the rear view of a ship without one", () => {
    const { rearViewColored: _rear, ...media } =
      model.media as unknown as Record<string, unknown>;

    expect(drawn(mountBlueprint(media))).toEqual(["top", "side", "front"]);
  });

  it("draws nothing for a ship without fleetchart views", () => {
    const wrapper = mountBlueprint({});

    expect(wrapper.find("[data-test='ship-blueprint']").exists()).toBe(false);
  });

  it("switches the ship's state from its header", async () => {
    const wrapper = mountBlueprint(undefined, ["flight", "landed"]);

    await wrapper
      .find("[data-test='model-holo-state-landed']")
      .trigger("click");

    expect(wrapper.emitted("update:state")).toEqual([["landed"]]);
  });

  it("keeps the drawn pose until the next one's pictures have loaded", async () => {
    let loaded = () => {};
    const decoded = new Promise<void>((resolve) => {
      loaded = resolve;
    });
    vi.stubGlobal(
      "Image",
      class {
        src = "";
        decode = () => decoded;
      },
    );

    const wrapper = mountBlueprint(undefined, ["flight", "landed"]);
    const drawnPose = () =>
      wrapper
        .find("[data-test='ship-blueprint-drawing']")
        .attributes("aria-busy");

    expect(drawnPose()).toBe("false");

    await wrapper.setProps({ state: "landed" as never });

    expect(drawnPose()).toBe("true");

    loaded();
    await flushPromises();

    expect(drawnPose()).toBe("false");
  });

  it("offers no switch for a ship with one state", () => {
    expect(
      mountBlueprint(undefined, ["flight"])
        .find("[data-test='model-holo-states']")
        .exists(),
    ).toBe(false);
  });
});
