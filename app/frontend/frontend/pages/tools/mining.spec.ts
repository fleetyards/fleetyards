import { describe, expect, it, vi } from "vitest";
import { createMemoryHistory, createRouter } from "vue-router";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { useFiltersStore } from "@/shared/stores/filters";
import {
  MiningCategoryEnum,
  MiningModuleActivationEnum,
  NullableDepositSettingEnum,
  type MiningReach,
  type MiningRock,
} from "@/services/fyApi";
import Component from "./mining.vue";

const rock = (name: string, massMin: number, massMax: number): MiningRock => ({
  name,
  category: MiningCategoryEnum.SHIP,
  setting: NullableDepositSettingEnum.ASTEROID,
  scuMin: 7,
  scuMax: 59.2,
  massMin,
  massMax,
  decayPerMass: 1,
  ores: [],
});

// A 1 000 power head on a rock of no resistance cracks up to 1 000 t.
const catalogue: MiningReach = {
  lasers: [
    {
      slug: "arbor-mh1",
      name: "Arbor MH1 Mining Laser",
      size: "1",
      manufacturer: null,
      category: MiningCategoryEnum.SHIP,
      fracturePower: 1000,
      resistanceModifier: 25,
      moduleSlots: 1,
      models: [
        { slug: "hyun", name: "Hyūn" },
        { slug: "prospector", name: "Prospector" },
      ],
    },
  ],
  modules: [
    {
      slug: "rieger-c1",
      name: "Rieger-C1 Module",
      activation: MiningModuleActivationEnum.PASSIVE,
      fracturePower: 20,
      resistanceModifier: null,
    },
  ],
  tools: [],
  rocks: [
    rock("Light (Ore)", 100, 500),
    rock("Middling (Ore)", 500, 1500),
    rock("Heavy (Ore)", 2000, 3000),
  ],
};

vi.mock("@/services/fyApi", async (importOriginal) => ({
  ...(await importOriginal<Record<string, unknown>>()),
  useMiningReach: () => ({
    data: ref(catalogue),
    isPending: ref(false),
    isFetching: ref(false),
    isLoading: ref(false),
    isRefetching: ref(false),
    error: ref(null),
  }),
}));

const mountAt = async (query: Record<string, string> = {}) => {
  const router = createRouter({
    history: createMemoryHistory(),
    routes: [
      {
        path: "/tools/mining/",
        name: "mining-reach",
        component: { template: "<div />" },
      },
    ],
  });
  await router.push({ path: "/tools/mining/", query });

  const wrapper = await mountWithDefaults(Component, { plugins: [router] });

  return { wrapper, router };
};

const mount = async () => (await mountAt()).wrapper;

describe("pages/tools/mining", () => {
  it("names the head alone and the ships that carry it beneath", async () => {
    const wrapper = await mount();

    expect(wrapper.find('[data-test="mining-reach-head"]').text()).toContain(
      "Arbor MH1 Mining Laser",
    );
    expect(
      wrapper.find('[data-test="mining-reach-head"]').text(),
    ).not.toContain("Prospector");
    expect(wrapper.find('[data-test="mining-reach-mounted"]').text()).toMatch(
      /Hyūn, Prospector/,
    );
  });

  it("gives the head a slot tray per module slot", async () => {
    const wrapper = await mount();

    expect(wrapper.find('[data-test="mining-reach-module-1"]').exists()).toBe(
      true,
    );
    expect(wrapper.find('[data-test="mining-reach-module-2"]').exists()).toBe(
      false,
    );
  });

  it("marks where the reach falls along a rock's mass range", async () => {
    const wrapper = await mount();

    const fills = wrapper
      .findAll('[data-test="mining-reach-range"]')
      .map((range) => range.find(".mining-reach__fill").attributes("style"));

    expect(fills).toEqual(["width: 100%;", "width: 50%;", "width: 0%;"]);
  });

  it("opens on the loadout in its address", async () => {
    const { wrapper } = await mountAt({
      head: "arbor-mh1",
      modules: "rieger-c1",
      resistance: "50",
    });
    const saveFilter = vi.spyOn(useFiltersStore(), "saveFilter");

    expect(wrapper.find('[data-test="mining-reach-power"]').text()).toMatch(
      /1\D?200/,
    );
    expect(saveFilter).toHaveBeenLastCalledWith("/tools/mining/", {
      query: {
        head: "arbor-mh1",
        modules: "rieger-c1",
        resistance: "50",
      },
      viewKeys: [],
    });
  });

  it("drops the modules of a head that is gone", async () => {
    const { wrapper } = await mountAt({
      head: "removed-head",
      modules: "rieger-c1",
    });

    expect(wrapper.find('[data-test="mining-reach-power"]').text()).toMatch(
      /1\D?000/,
    );
  });

  it("writes and remembers what is picked, and nothing it opens with", async () => {
    const { wrapper, router } = await mountAt();
    const saveFilter = vi.spyOn(useFiltersStore(), "saveFilter");

    expect(saveFilter).not.toHaveBeenCalled();

    await wrapper
      .find('[data-test="mining-reach-category-vehicle"]')
      .trigger("click");

    expect(saveFilter).toHaveBeenLastCalledWith("/tools/mining/", {
      query: { category: "vehicle" },
      viewKeys: [],
    });
    await vi.waitFor(() =>
      expect(router.currentRoute.value.query).toEqual({ category: "vehicle" }),
    );
  });

  it("groups the rocks by verdict", async () => {
    const wrapper = await mount();

    const groups = wrapper
      .findAll('[data-test^="mining-reach-group-"]')
      .map((group) => [
        group.attributes("data-test"),
        group
          .findAll('[data-test="mining-reach-rock"]')
          .map((row) => row.text()),
      ]);

    expect(groups).toEqual([
      ["mining-reach-group-all", [expect.stringContaining("Light (Ore)")]],
      ["mining-reach-group-some", [expect.stringContaining("Middling (Ore)")]],
      ["mining-reach-group-none", [expect.stringContaining("Heavy (Ore)")]],
    ]);
  });

  it("states the loadout's resistance modifier as a percentage", async () => {
    const wrapper = await mount();

    expect(wrapper.find('[data-test="mining-reach-modifier"]').text()).toMatch(
      /^\+25\s%$/,
    );
  });

  it("says so when a tool has no rocks", async () => {
    const wrapper = await mount();

    await wrapper
      .find('[data-test="mining-reach-category-vehicle"]')
      .trigger("click");

    expect(wrapper.findAll('[data-test="mining-reach-rock"]')).toHaveLength(0);
    expect(wrapper.find('[data-test="mining-reach-no-rocks"]').exists()).toBe(
      true,
    );
    expect(wrapper.find(".mining-reach__legend").exists()).toBe(false);
  });
});
