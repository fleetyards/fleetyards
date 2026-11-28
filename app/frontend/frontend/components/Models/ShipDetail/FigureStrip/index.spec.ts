import { mount } from "@vue/test-utils";
import { createTestingPinia } from "@pinia/testing";
import { VueQueryPlugin } from "@tanstack/vue-query";
import type { Model } from "@/services/fyApi";

vi.mock("@/shared/composables/useI18n", () => ({
  useI18n: () => ({
    t: (key: string) => key,
    toNumber: (value: number | string) => String(value),
  }),
}));

import FigureStrip from "./index.vue";

const model = {
  slug: "carrack",
  crew: { value: 6 },
  metrics: {
    length: 125.6,
    beam: 71.7,
    height: 27.5,
    mass: 3275900,
    cargo: 456,
    personalInventory: 8.9,
  },
  landingServices: [],
} as unknown as Model;

const mountStrip = (holdsElsewhere: boolean) =>
  mount(FigureStrip, {
    props: { model, holdsElsewhere },
    global: {
      plugins: [createTestingPinia(), VueQueryPlugin],
      directives: { Tooltip: {} },
    },
  });

const figures = (wrapper: ReturnType<typeof mountStrip>) =>
  wrapper
    .findAll("[data-test^='ship-detail-figure-']")
    .map((figure) =>
      figure.attributes("data-test")?.replace("ship-detail-figure-", ""),
    );

describe("ShipDetailFigureStrip", () => {
  it("shows the holds where the page has no summary of them", () => {
    expect(figures(mountStrip(false))).toEqual([
      "length",
      "beam",
      "height",
      "mass",
      "crew",
      "inventory",
      "cargo",
    ]);
  });

  it("leaves the holds to the summary where the page has one", () => {
    expect(figures(mountStrip(true))).toEqual([
      "length",
      "beam",
      "height",
      "mass",
      "crew",
    ]);
  });
});
