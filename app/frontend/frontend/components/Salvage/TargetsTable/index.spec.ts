import { describe, expect, it } from "vitest";
import { createRouter, createWebHashHistory } from "vue-router";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { type ModelSalvageTarget, SalvageActionEnum } from "@/services/fyApi";

const targets = ref<ModelSalvageTarget[]>([]);

import Component from "./index.vue";

const router = createRouter({
  history: createWebHashHistory(),
  routes: [
    { path: "/", name: "home", component: { template: "<div />" } },
    { path: "/ships/:slug", name: "ship", component: { template: "<div />" } },
  ],
});

const mount = async () => {
  await router.push({ name: "home" });
  await router.isReady();

  return mountWithDefaults<typeof Component>(Component, {
    props: { targets: targets.value },
    plugins: [router],
  });
};

describe("SalvageTargetsTable", () => {
  it("lists the hulls it grinds down whole until another group is picked", async () => {
    targets.value = [
      {
        slug: "pisces",
        name: "Pisces",
        hullRadius: 7,
        action: SalvageActionEnum.DISINTEGRATE,
        seconds: 25.5,
      },
      {
        slug: "cutlass",
        name: "Cutlass",
        hullRadius: 20,
        action: SalvageActionEnum.FRACTURE,
        seconds: 41.6,
      },
      {
        slug: "carrack",
        name: "Carrack",
        hullRadius: 70,
        action: SalvageActionEnum.OUT_OF_REACH,
        seconds: null,
      },
    ];

    const wrapper = await mount();

    expect(wrapper.text()).toContain("Pisces");
    expect(wrapper.text()).not.toContain("Cutlass");

    await wrapper
      .find('[data-test="salvage-targets-fracture"]')
      .trigger("click");

    expect(wrapper.text()).toContain("Cutlass");
    expect(wrapper.text()).not.toContain("Pisces");
  });

  it("opens on the first group with hulls in it", async () => {
    targets.value = [
      {
        slug: "cutlass",
        name: "Cutlass",
        hullRadius: 20,
        action: SalvageActionEnum.FRACTURE,
        seconds: 41.6,
      },
    ];

    const wrapper = await mount();

    expect(wrapper.text()).toContain("Cutlass");
  });

  it("leaves out a group nothing falls into", async () => {
    targets.value = [
      {
        slug: "pisces",
        name: "Pisces",
        hullRadius: 7,
        action: SalvageActionEnum.DISINTEGRATE,
        seconds: 25.5,
      },
    ];

    const wrapper = await mount();

    expect(
      wrapper.find('[data-test="salvage-targets-disintegrate"]').exists(),
    ).toBe(true);
    expect(
      wrapper.find('[data-test="salvage-targets-fracture"]').exists(),
    ).toBe(false);
  });

  it("narrows the open group to the ships whose name matches", async () => {
    targets.value = [
      {
        slug: "pisces",
        name: "Pisces",
        hullRadius: 7,
        action: SalvageActionEnum.DISINTEGRATE,
        seconds: 25.5,
      },
      {
        slug: "aurora",
        name: "Aurora",
        hullRadius: 8,
        action: SalvageActionEnum.DISINTEGRATE,
        seconds: 29,
      },
    ];

    const wrapper = await mount();

    await wrapper.find('input[name="salvage-target-search"]').setValue("aur");

    expect(wrapper.text()).toContain("Aurora");
    expect(wrapper.text()).not.toContain("Pisces");
  });
});
