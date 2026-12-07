import { describe, expect, it } from "vitest";
import { createRouter, createWebHashHistory } from "vue-router";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import {
  MiningCategoryEnum,
  NullableDepositSettingEnum,
  type LocationDeposit,
} from "@/services/fyApi";
import Component from "./index.vue";

const deposit = (attrs: Partial<LocationDeposit> = {}): LocationDeposit => ({
  name: "Iron (Ore)",
  category: MiningCategoryEnum.SHIP,
  setting: NullableDepositSettingEnum.SURFACE,
  share: 0.3263,
  ores: [
    {
      slug: "iron-ore",
      name: "Iron (Ore)",
      minPercentage: 44,
      maxPercentage: 100,
    },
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

const mount = async (deposits: LocationDeposit[]) =>
  mountWithDefaults(Component, {
    props: { deposits },
    plugins: [await router()],
  });

describe("Locations/Deposits", () => {
  it("groups the rocks by tool, ship first, and leaves out tools with none", async () => {
    const wrapper = await mount([
      deposit({
        name: "Hadanite",
        category: MiningCategoryEnum.HAND,
        setting: null,
      }),
      deposit(),
    ]);

    const groups = wrapper.findAll(".location-deposits__group");

    expect(groups.map((group) => group.attributes("data-test"))).toEqual([
      "location-deposits-ship",
      "location-deposits-hand",
    ]);
  });

  it("shows each rock's share of the place and links its ores", async () => {
    const wrapper = await mount([deposit()]);

    expect(wrapper.find(".location-deposits__share").text()).toMatch(
      /^32[.,]6%$/,
    );
    expect(wrapper.find(".location-deposits__ore").text()).toMatch(
      /Iron \(Ore\)\s*44%–100%/,
    );
  });
});
