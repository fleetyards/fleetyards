import { beforeEach, describe, expect, it, vi } from "vitest";
import { createRouter, createWebHashHistory } from "vue-router";
import { mountWithDefaults } from "@/shared/utils/TestUtils";

const salvagers = ref<
  {
    slug: string;
    name: string;
    maxRadius: number;
    action: string;
    seconds: number | null;
  }[]
>([]);

vi.mock("@/services/fyApi", async (importOriginal) => ({
  ...(await importOriginal<typeof import("@/services/fyApi")>()),
  useModelSalvagers: () => ({
    data: computed(() => ({ hullRadius: 30, salvagers: salvagers.value })),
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
    props: { modelSlug: "cutlass" },
    plugins: [router],
  });
};

// The cards' pictures are lazy, and jsdom has no IntersectionObserver for them.
beforeEach(() => {
  vi.stubGlobal(
    "IntersectionObserver",
    class {
      observe() {}
      unobserve() {}
      disconnect() {}
    },
  );
});

describe("ModelsSalvagersList", () => {
  it("renders nothing when no salvager reaches the hull", async () => {
    salvagers.value = [
      {
        slug: "vulture",
        name: "Vulture",
        maxRadius: 20,
        action: "out_of_reach",
        seconds: null,
      },
    ];

    const wrapper = await mount();

    expect(wrapper.find("#salvaged-by").exists()).toBe(false);
  });

  it("says how many disintegrate it whole and how many fracture it first", async () => {
    salvagers.value = [
      {
        slug: "reclaimer",
        name: "Reclaimer",
        maxRadius: 45,
        action: "disintegrate",
        seconds: 60,
      },
      {
        slug: "fortune",
        name: "Fortune",
        maxRadius: 45,
        action: "disintegrate",
        seconds: 70,
      },
      {
        slug: "salvation",
        name: "Salvation",
        maxRadius: 35,
        action: "fracture",
        seconds: 40,
      },
    ];

    const wrapper = await mount();

    expect(wrapper.find('[data-test="salvagers-summary"]').text()).toBe(
      "Disintegrated whole by 2 salvagers. Fractured first by 1 salvager.",
    );
  });

  it("leaves out the fracture sentence when every salvager disintegrates it", async () => {
    salvagers.value = [
      {
        slug: "reclaimer",
        name: "Reclaimer",
        maxRadius: 45,
        action: "disintegrate",
        seconds: 60,
      },
    ];

    const wrapper = await mount();

    expect(wrapper.find('[data-test="salvagers-summary"]').text()).toBe(
      "Disintegrated whole by 1 salvager.",
    );
  });
});
