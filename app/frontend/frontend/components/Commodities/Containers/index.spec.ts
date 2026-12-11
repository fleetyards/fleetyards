import { beforeEach, describe, expect, it, vi } from "vitest";
import { mount } from "@vue/test-utils";
import { type CommodityContainer, type MediaFile } from "@/services/fyApi";

const emit = vi.hoisted(() => vi.fn());

vi.mock("@/shared/composables/useComlink", () => ({
  useComlink: () => ({ emit }),
}));

vi.mock("@/shared/composables/useI18n", () => ({
  useI18n: () => ({
    t: (key: string) => (key === "number.units.cargo" ? "SCU" : key),
    toQuantity: (value: number) => String(value),
  }),
}));

import CommodityContainers from "./index.vue";

const file = (name: string): MediaFile => ({
  name,
  contentType: "image/webp",
  size: 1000,
  url: `https://example.test/${name}`,
  mediumUrl: `https://example.test/medium/${name}`,
});

const container = (
  size: number,
  media: CommodityContainer["media"] = {},
): CommodityContainer => ({
  key: `crate_metal_${size}scu`,
  name: `Metal Crate, ${size} SCU`,
  size,
  media: { angledView: file(`${size}.webp`), ...media },
});

const mountContainers = (containers: CommodityContainer[]) =>
  mount(CommodityContainers, {
    props: { containers },
    global: {
      stubs: { MetricsCard: { template: "<section><slot /></section>" } },
    },
  });

describe("CommodityContainers", () => {
  beforeEach(() => {
    emit.mockClear();
  });

  it("shows each container with its size", () => {
    const wrapper = mountContainers([container(0.125), container(8)]);

    const items = wrapper.findAll("[data-test='commodity-container']");

    expect(items.map((item) => item.text())).toEqual(["0.125 SCU", "8 SCU"]);
    expect(items[1].find("img").attributes()).toMatchObject({
      src: "https://example.test/medium/8.webp",
      alt: "Metal Crate, 8 SCU",
    });
  });

  it("opens the holo of a container that has one", async () => {
    const crate = container(8, { holo: file("holo.glb") });
    const wrapper = mountContainers([crate]);

    await wrapper.find("button").trigger("click");

    expect(emit).toHaveBeenCalledWith(
      "open-modal",
      expect.objectContaining({
        fullscreen: true,
        props: { media: crate.media },
      }),
    );
  });

  it("leaves a container without a holo as a picture", async () => {
    const wrapper = mountContainers([container(8)]);

    await wrapper.find("[data-test='commodity-container']").trigger("click");

    expect(wrapper.find("button").exists()).toBe(false);
    expect(emit).not.toHaveBeenCalled();
  });

  it("is not there without containers", () => {
    expect(mountContainers([]).find("section").exists()).toBe(false);
  });
});
