import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { flushPromises } from "@vue/test-utils";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { createRouter, createWebHashHistory } from "vue-router";
import {
  type ModelSalvageShip,
  SalvageMaterialSourceEnum,
} from "@/services/fyApi";

const ship = (
  slug: string,
  name: string,
  disintegrationMaxRadius: number,
): ModelSalvageShip => ({
  slug,
  name,
  disintegrationMaxRadius,
  fractureMaxRadius: disintegrationMaxRadius - 4,
  materials: [
    {
      source: SalvageMaterialSourceEnum.SCRAPING,
      slug: "recycled-material-composite",
      name: "Recycled Material Composite",
      soldSlug: "recycled-material-composite",
      soldName: "Recycled Material Composite",
      price: 8300,
    },
  ],
});

const requested: string[] = [];

vi.mock("@/services/fyApi", async (importOriginal) => ({
  ...(await importOriginal<typeof import("@/services/fyApi")>()),
  useSalvageShips: () => ({
    data: computed(() => ({
      salvagers: [
        ship("drak-vulture", "Vulture", 44.55),
        ship("aegs-reclaimer", "Reclaimer", 255),
      ],
    })),
    isSuccess: ref(true),
    isError: ref(false),
    isLoading: ref(false),
    isFetching: ref(false),
  }),
  useModelSalvageTargets: (slug: Ref<string>) => {
    watch(slug, (value) => requested.push(value), { immediate: true });

    return {
      data: computed(() => ({
        disintegrationMaxRadius: 1,
        fractureMaxRadius: 1,
        targets: [],
      })),
      isSuccess: ref(true),
      isError: ref(false),
      isLoading: ref(false),
      isFetching: ref(false),
    };
  },
}));

import Component from "./salvage.vue";

const router = createRouter({
  history: createWebHashHistory(),
  routes: [
    {
      path: "/tools/salvage/",
      name: "salvage",
      component: { template: "<div />" },
      meta: { title: "tools.salvage" },
    },
    { path: "/ships/:slug", name: "ship", component: { template: "<div />" } },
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

const mount = async (query: Record<string, string> = {}) => {
  await router.push({ name: "salvage", query });
  await router.isReady();

  const wrapper = await mountWithDefaults<typeof Component>(Component, {
    plugins: [router],
  });
  await flushPromises();

  return wrapper;
};

// The cards' pictures are lazy, and jsdom has no IntersectionObserver for them.
beforeEach(() => {
  requested.length = 0;
  vi.stubGlobal(
    "IntersectionObserver",
    class {
      observe() {}
      unobserve() {}
      disconnect() {}
    },
  );
});

describe("ToolsSalvagePage", () => {
  it("opens on the salvager with the furthest reach", async () => {
    const wrapper = await mount();

    expect(
      wrapper
        .find('[data-test="salvage-pick-aegs-reclaimer"]')
        .attributes("aria-current"),
    ).toBe("true");
    expect(requested).toEqual(["aegs-reclaimer"]);
  });

  it("opens on the salvager the link names, and switches on a pick", async () => {
    const wrapper = await mount({ salvager: "drak-vulture" });

    expect(requested.at(-1)).toBe("drak-vulture");

    await wrapper
      .find('[data-test="salvage-pick-aegs-reclaimer"]')
      .trigger("click");
    await flushPromises();

    expect(router.currentRoute.value.query.salvager).toBe("aegs-reclaimer");
    expect(requested.at(-1)).toBe("aegs-reclaimer");
    expect(wrapper.text()).toContain("Recycled Material Composite");
  });

  it("names no stand-in for a salvager it does not list", async () => {
    const wrapper = await mount({ salvager: "hidden-ship" });

    expect(wrapper.find('[data-test="salvage-page-unknown"]').exists()).toBe(
      true,
    );
    expect(wrapper.find('[data-test="salvage-page-summary"]').exists()).toBe(
      false,
    );
  });
});
