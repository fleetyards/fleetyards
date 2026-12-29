import { describe, it, expect, vi } from "vitest";
import { mount } from "@vue/test-utils";
import type { Model, ModelMetrics } from "@/services/fyApi";
import { ModelStateEnum } from "@/frontend/composables/useModelStates";

vi.mock("@/shared/composables/useI18n", () => ({
  useI18n: () => ({
    t: (key: string, params?: { count?: number; capacity?: string }) =>
      params?.capacity !== undefined
        ? `${key}:${params.capacity}`
        : params?.count === undefined
          ? key
          : `${key}:${params.count}`,
    toNumber: (value: number | string) => String(value),
    toDollar: (value: number) => String(value),
    toUEC: (value: number) => String(value),
  }),
}));

vi.mock("@/shared/composables/useComlink", () => ({
  useComlink: () => ({ emit: vi.fn() }),
}));

vi.mock("@/frontend/composables/useLandingServiceIcons", () => ({
  useLandingServiceIcons: () => ({
    iconsFor: (services?: string[] | null) =>
      (services ?? []).map((key) => ({
        key,
        label: `label.${key}`,
        url: `/icons/${key}.svg`,
      })),
  }),
}));

import BaseMetrics from "./index.vue";

function model(
  metrics: Partial<ModelMetrics> = {},
  overrides: Partial<Model> = {},
): Model {
  return {
    availability: {},
    crew: { value: 4, label: "4" },
    metrics: { length: 23.58, beam: 19.62, height: 3.28, ...metrics },
    ...overrides,
  } as Model;
}

const mountCard = (
  state: ModelStateEnum,
  metrics: Partial<ModelMetrics> = {},
  overrides: Partial<Model> = {},
) =>
  mount(BaseMetrics, {
    props: { model: model(metrics, overrides), state },
    global: {
      stubs: {
        MetricsCard: {
          template: "<div><slot name='head' /><slot /></div>",
        },
      },
      directives: { Tooltip: {} },
    },
  });

const tiles = (wrapper: ReturnType<typeof mountCard>) =>
  wrapper.findAll(".metrics-card__tile__value").map((tile) => tile.text());

describe("the dimensions the card shows", () => {
  it("shows the flight figures, and no state chip for them", () => {
    const wrapper = mountCard(ModelStateEnum.FLIGHT, { landedHeight: 4.24 });

    expect(tiles(wrapper).slice(0, 3)).toEqual(["23.58", "19.62", "3.28"]);
    expect(wrapper.find('[data-test="model-state-chip"]').exists()).toBe(false);
  });

  // One figure, never two: the chip is what says which state it is.
  it("swaps in the landed figure and names the state", () => {
    const wrapper = mountCard(ModelStateEnum.LANDED, { landedHeight: 4.24 });

    expect(tiles(wrapper).slice(0, 3)).toEqual(["23.58", "19.62", "4.24"]);
    expect(wrapper.find('[data-test="model-state-chip"]').text()).toBe(
      "labels.model.state.landed",
    );
  });
});

describe("the in-game only chip", () => {
  it("names a ship the pledge store never sells", () => {
    const wrapper = mountCard(ModelStateEnum.FLIGHT, {}, { ingameOnly: true });

    expect(wrapper.find('[data-test="model-ingame-only-chip"]').text()).toBe(
      "labels.model.ingameOnly",
    );
  });

  it("leaves a pledge ship unmarked", () => {
    const wrapper = mountCard(ModelStateEnum.FLIGHT, {}, { ingameOnly: false });

    expect(wrapper.find('[data-test="model-ingame-only-chip"]').exists()).toBe(
      false,
    );
  });
});

describe("the cannot-land chip", () => {
  it("names a ship that can't set down on a planet", () => {
    const wrapper = mountCard(
      ModelStateEnum.FLIGHT,
      {},
      { canLandOnPlanets: false },
    );

    expect(wrapper.find('[data-test="model-cannot-land-chip"]').text()).toBe(
      "labels.model.cannotLandOnPlanets",
    );
  });

  it("leaves a ship that lands unmarked", () => {
    const wrapper = mountCard(
      ModelStateEnum.FLIGHT,
      {},
      { canLandOnPlanets: true },
    );

    expect(wrapper.find('[data-test="model-cannot-land-chip"]').exists()).toBe(
      false,
    );
  });

  it("stays hidden for a payload cached before the field existed", () => {
    const wrapper = mountCard(
      ModelStateEnum.FLIGHT,
      {},
      {
        canLandOnPlanets: undefined,
      },
    );

    expect(wrapper.find('[data-test="model-cannot-land-chip"]').exists()).toBe(
      false,
    );
  });
});

describe("the medical beds the card shows", () => {
  const clinic = [{ tier: 2, name: "Clinic", beds: 4 }];

  it("shows the ship's own beside what a module brings", () => {
    const tile = mountCard(ModelStateEnum.FLIGHT, {
      medicalBeds: {
        tiers: [{ tier: 3, name: "Ambulance", beds: 6 }],
        respawnBeds: 6,
      },
      moduleMedicalBeds: clinic,
    }).find('[data-test="model-medical-beds"]');

    expect(tile.text()).toContain("6\u00a0×\u00a0T3");
    expect(tile.text()).toContain("model.medicalBedsViaModuleTiers");
  });

  it("has no tile for a ship without any", () => {
    expect(
      mountCard(ModelStateEnum.FLIGHT)
        .find('[data-test="model-medical-beds"]')
        .exists(),
    ).toBe(false);
  });
});

describe("the fabricator the card shows", () => {
  const tile = (metrics: Partial<ModelMetrics> = {}) =>
    mountCard(ModelStateEnum.FLIGHT, metrics).find(
      '[data-test="model-fabricator"]',
    );

  it("shows what it crafts faster", () => {
    const text = tile({
      fabricator: {
        name: "RediMake",
        bonus: { category: "weapons", timeMultiplier: 0.7 },
      },
    }).text();

    expect(text).toContain("model.fabricatorBonus.weapons");
    expect(text).toContain("model.fabricatorFaster");
  });

  it("has no tile for a ship without one", () => {
    expect(tile().exists()).toBe(false);
  });
});

describe("the ejection seats the card shows", () => {
  const tile = (metrics = {}) =>
    mountCard(ModelStateEnum.FLIGHT, metrics).find(
      '[data-test="model-ejection-seats"]',
    );

  it("counts them", () => {
    expect(tile({ ejectionSeats: 2 }).text()).toContain("2");
  });

  it("has no tile for a ship without any", () => {
    expect(tile().exists()).toBe(false);
  });
});

describe("the beds the card shows", () => {
  it("names the berths behind the crew, in the crew's own figure", () => {
    const wrapper = mountCard(ModelStateEnum.FLIGHT, { beds: 4 });
    const crewTile = wrapper
      .findAll(".metrics-card__tile")
      .find((tile) => tile.text().includes("model.crew"));

    expect(
      crewTile
        ?.get('.metrics-card__tile__value [data-test="model-beds"]')
        .text(),
    ).toContain("model.beds:4");
  });

  it("leaves the crew tile alone for an interior that places no beds", () => {
    const wrapper = mountCard(ModelStateEnum.FLIGHT);

    expect(wrapper.find('[data-test="model-beds"]').exists()).toBe(false);
  });
});

describe("the cargo tile", () => {
  const storageTile = (overrides: Partial<Model>) =>
    mountCard(ModelStateEnum.FLIGHT, { cargo: 224 }, overrides).find(
      '[data-test="model-additional-storage"]',
    );

  it("adds salvage and ore storage in brackets after the cargo", () => {
    const tile = storageTile({
      storageContainers: [
        { name: "storage", capacity: 64, kind: "salvage" },
        { name: "pod_1", capacity: 8, kind: "ore" },
        { name: "pod_2", capacity: 8, kind: "ore" },
      ],
    } as Partial<Model>);

    expect(tile.text()).toBe(
      "(model.additionalStorage.ore:16, model.additionalStorage.salvage:64)",
    );
  });

  it("adds nothing for a ship that holds only cargo", () => {
    expect(storageTile({ storageContainers: [] }).exists()).toBe(false);
  });
});

describe("the services a ship gives a ship landed on it", () => {
  it("lists each with its icon and name", () => {
    const wrapper = mountCard(
      ModelStateEnum.FLIGHT,
      {},
      { landingServices: ["repair", "hydrogen_refuel"] },
    );

    const services = wrapper.get('[data-test="model-landing-services"]');
    expect(services.findAll("img").map((img) => img.attributes("src"))).toEqual(
      ["/icons/repair.svg", "/icons/hydrogen_refuel.svg"],
    );
    expect(services.text()).toContain("label.repair");
  });

  it("lists the areas they apply in, by the name an admin gave, or numbered", () => {
    const wrapper = mountCard(
      ModelStateEnum.FLIGHT,
      {},
      {
        landingServices: ["repair"],
        servicingAreas: [
          {
            key: "a#bay",
            name: "Vehicle bay",
            width: 15,
            length: 45,
            height: 6,
          },
          { key: "a#deck", width: 9, length: 14, height: 5 },
        ],
      },
    );

    const rows = wrapper
      .get('[data-test="model-servicing-areas"]')
      .findAll(".metrics-card__row")
      .map((row) => [
        row.get(".metrics-card__row__label").text(),
        row.get(".metrics-card__row__value").text().replace(/\s+/g, " "),
      ]);
    expect(rows).toEqual([
      ["Vehicle bay", "45 × 15 × 6 m"],
      ["model.servicingArea", "14 × 9 × 5 m"],
    ]);
  });

  it("leaves the section out for a ship that services none", () => {
    const wrapper = mountCard(
      ModelStateEnum.FLIGHT,
      {},
      { landingServices: [] },
    );

    expect(wrapper.find('[data-test="model-landing-services"]').exists()).toBe(
      false,
    );
  });
});
