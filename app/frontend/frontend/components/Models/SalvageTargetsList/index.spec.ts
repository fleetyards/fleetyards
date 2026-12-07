import { describe, expect, it, vi } from "vitest";
import { createRouter, createWebHashHistory } from "vue-router";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { type ModelSalvageTarget, SalvageActionEnum } from "@/services/fyApi";

const targets = ref<ModelSalvageTarget[]>([]);

vi.mock("@/services/fyApi", async (importOriginal) => ({
  ...(await importOriginal<typeof import("@/services/fyApi")>()),
  useModelSalvageTargets: () => ({
    data: computed(() => ({
      disintegrationMaxRadius: 44.55,
      fractureMaxRadius: 40.5,
      targets: targets.value,
    })),
    isSuccess: ref(true),
    isError: ref(false),
    isLoading: ref(false),
  }),
}));

import Component from "./index.vue";

const router = createRouter({
  history: createWebHashHistory(),
  routes: [
    { path: "/", name: "home", component: { template: "<div />" } },
    {
      path: "/tools/salvage/",
      name: "salvage",
      component: { template: "<div />" },
    },
  ],
});

const mount = async () => {
  await router.push({ name: "home" });
  await router.isReady();

  return mountWithDefaults<typeof Component>(Component, {
    props: { modelSlug: "drak-vulture" },
    plugins: [router],
  });
};

describe("ModelsSalvageTargetsList", () => {
  it("renders nothing for a ship without a salvage arm", async () => {
    targets.value = [];

    const wrapper = await mount();

    expect(wrapper.find("#salvage-reach").exists()).toBe(false);
  });

  it("sums up the reach and links to the salvage tool with this ship picked", async () => {
    targets.value = [
      {
        slug: "pisces",
        name: "Pisces",
        hullRadius: 7,
        action: SalvageActionEnum.DISINTEGRATE,
        seconds: 25.5,
      },
      {
        slug: "idris",
        name: "Idris",
        hullRadius: 120,
        action: SalvageActionEnum.OUT_OF_REACH,
        seconds: null,
      },
    ];

    const wrapper = await mount();

    expect(
      wrapper.find('[data-test="salvage-reach-summary"]').text(),
    ).toContain("Disintegrates 1 of 2 hulls whole.");
    expect(
      wrapper.find('[data-test="salvage-reach-overview"]').attributes("href"),
    ).toBe("#/tools/salvage/?salvager=drak-vulture");
  });
});
