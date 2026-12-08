import { describe, expect, it } from "vitest";
import { createRouter, createWebHashHistory } from "vue-router";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import {
  LocationKindEnum,
  MiningCategoryEnum,
  NullableDepositSettingEnum,
  type OreDeposit,
} from "@/services/fyApi";
import Component from "./index.vue";

const deposit = (attrs: Partial<OreDeposit> = {}): OreDeposit => ({
  name: "Gold (Ore)",
  category: MiningCategoryEnum.SHIP,
  setting: NullableDepositSettingEnum.ASTEROID,
  minPercentage: 42,
  maxPercentage: 90,
  scuMin: 0.47,
  scuMax: 59.16,
  massMin: 272.09,
  massMax: 66542.89,
  spawns: [
    {
      name: "Arial",
      share: 0.12,
      location: {
        id: "00000000-0000-4000-8000-000000000001",
        name: "Arial",
        slug: "arial",
        kind: LocationKindEnum.MOON,
        parentName: "Hurston",
      },
    },
    { name: "Aaron Halo", share: 0.103, location: null },
  ],
  ...attrs,
});

const router = async () => {
  const instance = createRouter({
    history: createWebHashHistory(),
    routes: [
      { path: "/", name: "home", component: { template: "<div />" } },
      {
        path: "/locations/:slug",
        name: "location",
        component: { template: "<div />" },
      },
      {
        path: "/catalogue/ores/:slug",
        name: "ore",
        component: { template: "<div />" },
      },
    ],
  });

  await instance.push({ name: "home" });
  await instance.isReady();

  return instance;
};

const mount = async (deposits: OreDeposit[]) =>
  mountWithDefaults(Component, {
    props: { deposits },
    plugins: [await router()],
  });

describe("Ores/Deposits", () => {
  it("states the ore's share of the rock as the range the game rolls from", async () => {
    const wrapper = await mount([deposit()]);

    expect(wrapper.find(".ore-deposits__share").text()).toBe("42%–90%");
    expect(wrapper.find(".ore-deposits__kind").text()).toMatch(
      /Ship\s*·\s*Asteroid/,
    );
  });

  it("links the places with a page and names the fields without one", async () => {
    const wrapper = await mount([deposit()]);

    const spawns = wrapper.findAll(".ore-deposits__spawn");

    expect(spawns[0].element.tagName).toBe("A");
    expect(spawns[0].text()).toMatch(/Arial\s*12%/);
    expect(spawns[1].element.tagName).toBe("SPAN");
    expect(spawns[1].text()).toMatch(/Aaron Halo\s*10[.,]3%/);
  });

  it("states how much a rock yields and weighs, from a pebble to a boulder", async () => {
    const wrapper = await mount([deposit()]);

    const size = wrapper.find('[data-test="rock-size"]').text();

    expect(size).toMatch(/0[.,]47–59[.,]2 SCU/);
    expect(size).toMatch(/272–66[.,\s\u202f]?543 t/);
  });

  it("leaves the size out for a rock the export has not sized", async () => {
    const wrapper = await mount([
      deposit({ scuMin: null, scuMax: null, massMin: null, massMax: null }),
    ]);

    expect(wrapper.find('[data-test="rock-size"]').exists()).toBe(false);
  });

  it("says so when the rock spawns nowhere a reader could find", async () => {
    const wrapper = await mount([deposit({ spawns: [] })]);

    expect(wrapper.find(".ore-deposits__none").exists()).toBe(true);
  });
});
