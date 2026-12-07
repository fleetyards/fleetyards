import { describe, expect, it, vi } from "vitest";
import { createRouter, createWebHashHistory } from "vue-router";
import { mountWithDefaults } from "@/shared/utils/TestUtils";

const targets = ref<
  {
    slug: string;
    name: string;
    hullRadius: number;
    action: string;
    seconds: number | null;
  }[]
>([]);

vi.mock("@/services/fyApi", async (importOriginal) => ({
  ...(await importOriginal<typeof import("@/services/fyApi")>()),
  useModelSalvageTargets: () => ({
    data: computed(() => ({
      disintegrationMaxRadius: 18,
      fractureMaxRadius: 23.4,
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
    { path: "/ships/:slug", name: "ship", component: { template: "<div />" } },
  ],
});

const mount = async () => {
  await router.push({ name: "home" });
  await router.isReady();

  return mountWithDefaults<typeof Component>(Component, {
    props: { modelSlug: "salvation" },
    plugins: [router],
  });
};

describe("ModelsSalvageTargetsList", () => {
  it("renders nothing for a ship without a salvage arm", async () => {
    targets.value = [];

    const wrapper = await mount();

    expect(wrapper.find("#salvage-reach").exists()).toBe(false);
  });

  it("lists the hulls it grinds down whole until another group is picked", async () => {
    targets.value = [
      {
        slug: "pisces",
        name: "Pisces",
        hullRadius: 7,
        action: "disintegrate",
        seconds: 25.5,
      },
      {
        slug: "cutlass",
        name: "Cutlass",
        hullRadius: 20,
        action: "fracture",
        seconds: 41.6,
      },
      {
        slug: "carrack",
        name: "Carrack",
        hullRadius: 70,
        action: "out_of_reach",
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
        action: "fracture",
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
        action: "disintegrate",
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
    expect(wrapper.text()).toContain("Disintegrates 1 of 1 hulls whole.");
  });
});
