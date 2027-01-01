import { describe, expect, it } from "vitest";
import { createRouter, createWebHashHistory } from "vue-router";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import {
  type ModelSalvageMaterial,
  SalvageMaterialSourceEnum,
} from "@/services/fyApi";
import Component from "./index.vue";

const router = createRouter({
  history: createWebHashHistory(),
  routes: [
    { path: "/", name: "home", component: { template: "<div />" } },
    {
      path: "/catalogue/commodities/:slug/",
      name: "commodity",
      component: { template: "<div />" },
    },
    {
      path: "/tools/trade-routes/",
      name: "trade-routes",
      component: { template: "<div />" },
    },
  ],
});

const mount = async (materials: ModelSalvageMaterial[]) => {
  await router.push({ name: "home" });
  await router.isReady();

  return mountWithDefaults<typeof Component>(Component, {
    props: { materials },
    plugins: [router],
  });
};

const rubble: ModelSalvageMaterial = {
  source: SalvageMaterialSourceEnum.DISINTEGRATION,
  slug: "construction-rubble",
  name: "Construction Rubble",
  soldSlug: "construction-materials",
  soldName: "Construction Materials",
  price: 12000,
};

describe("SalvageMaterials", () => {
  it("prices a raw material as what it refines into, and links there", async () => {
    const wrapper = await mount([rubble]);

    expect(wrapper.text()).toContain("Construction Rubble");
    expect(wrapper.text()).toContain(
      "Sold as Construction Materials after refining",
    );
    expect(wrapper.find('[data-test="salvage-material-price"]').text()).toMatch(
      /^12\D000 aUEC \/ SCU$/,
    );
    expect(
      wrapper.find('[data-test="salvage-material-sell"]').attributes("href"),
    ).toBe("#/catalogue/commodities/construction-materials/");
    expect(
      wrapper.find('[data-test="salvage-material-routes"]').attributes("href"),
    ).toBe("#/tools/trade-routes/?commodity=construction-materials");
  });

  it("says so when no terminal buys it", async () => {
    const wrapper = await mount([
      {
        ...rubble,
        source: SalvageMaterialSourceEnum.SCRAPING,
        soldSlug: rubble.slug,
        soldName: rubble.name,
        price: null,
      },
    ]);

    expect(wrapper.text()).toContain("No terminal buys it");
    expect(wrapper.text()).not.toContain("after refining");
  });
});
