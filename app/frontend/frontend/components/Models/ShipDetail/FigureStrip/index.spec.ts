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

vi.mock("@/services/fyApi", async (importOriginal) => ({
  ...(await importOriginal<typeof import("@/services/fyApi")>()),
  useModelPositions: () => ({
    data: ref([
      { positionType: "pilot", name: "Pilot" },
      { positionType: "copilot", name: "Copilot" },
    ]),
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

const mountStrip = (summarized: boolean, ship = model) =>
  mount(FigureStrip, {
    props: { model: ship, summarized },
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
      "crew-positions",
    ]);
  });

  it("leaves the holds to the summary where the page has one", () => {
    expect(figures(mountStrip(true))).toEqual([
      "length",
      "beam",
      "height",
      "mass",
      "crew",
      "crew-positions",
    ]);
  });

  it("has no on-board group for a ship that carries nothing", () => {
    expect(
      mountStrip(true).find("[data-test='ship-detail-on-board']").exists(),
    ).toBe(false);
  });

  it("shows the medical beds of a ship that has any, summary or not", () => {
    const medical = {
      ...model,
      metrics: {
        ...model.metrics,
        medicalBeds: {
          tiers: [{ tier: 2, name: "Clinic", beds: 1 }],
          respawnBeds: 1,
        },
      },
    } as Model;

    for (const summarized of [true, false]) {
      expect(
        mountStrip(summarized, medical)
          .find("[data-test='ship-detail-figure-medical-beds'] dd")
          .text(),
      ).toBe("1\u00a0×\u00a0T2");
    }
  });

  it("shows the fabricator of a ship that has one, summary or not", () => {
    const crafting = {
      ...model,
      metrics: {
        ...model.metrics,
        fabricator: {
          name: "RediMake",
          bonus: { category: "armor", timeMultiplier: 0.7 },
        },
      },
    } as Model;

    for (const summarized of [true, false]) {
      const figure = mountStrip(summarized, crafting).find(
        "[data-test='ship-detail-figure-fabricator'] dd",
      );

      expect(figure.text()).toContain("model.fabricatorBonus.armor");
      expect(figure.text()).toContain("30%");
    }
  });

  it("shows the ejection seats of a ship that has any, summary or not", () => {
    const ejecting = {
      ...model,
      metrics: { ...model.metrics, ejectionSeats: 2 },
    } as Model;

    for (const summarized of [true, false]) {
      expect(
        mountStrip(summarized, ejecting)
          .find("[data-test='ship-detail-figure-ejection-seats'] dd")
          .text(),
      ).toBe("2");
    }
  });
});
