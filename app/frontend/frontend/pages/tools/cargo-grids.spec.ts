import { flushPromises } from "@vue/test-utils";
import { describe, expect, it, vi } from "vitest";
import { createMemoryHistory, createRouter } from "vue-router";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import Component from "./cargo-grids.vue";

vi.mock("@/services/fyApi", async (importOriginal) => ({
  ...(await importOriginal<Record<string, unknown>>()),
  useModel: () => ({
    data: ref(),
    isLoading: ref(false),
    isPlaceholderData: ref(false),
  }),
  useModelModules: () => ({ data: ref() }),
}));

const { stub } = vi.hoisted(() => ({
  stub: (name: string) => ({
    default: { name, props: ["currentQuery", "navigate"], template: "<div />" },
  }),
}));

vi.mock("@/frontend/components/CargoGridViewer/index.vue", () =>
  stub("CargoGridViewer"),
);
vi.mock("@/frontend/components/CargoGrids/Models/Search/index.vue", () =>
  stub("CargoGridsModelsSearch"),
);
vi.mock("@/shared/components/FilteredList/SavedFilters/index.vue", () =>
  stub("SavedFilters"),
);

const mountAt = async (query: Record<string, string>) => {
  const router = createRouter({
    history: createMemoryHistory(),
    routes: [
      {
        path: "/tools/cargo-grids/",
        component: { template: "<div />" },
        meta: { title: "tools.cargoGrids" },
      },
    ],
  });
  await router.push({ path: "/tools/cargo-grids/", query });

  const wrapper = await mountWithDefaults(Component, { plugins: [router] });
  const saved = wrapper.findComponent({ name: "SavedFilters" });

  const apply = async (query: Record<string, string>) => {
    await saved.props("navigate")({ path: "/tools/cargo-grids/", query });
    await flushPromises();
  };

  return { router, saved, apply };
};

describe("pages/tools/cargo-grids", () => {
  it("offers what the page is set to for saving", async () => {
    const { saved } = await mountAt({
      ship: "retaliator",
      modules: "cargo-front",
      containers: "8x10",
    });

    expect(saved.props("currentQuery")).toEqual({
      ship: "retaliator",
      "modules.retaliator": "cargo-front",
      containers: "8x10",
    });
  });

  it("puts a saved set on the page, its modules included", async () => {
    const { router, saved, apply } = await mountAt({ ship: "caterpillar" });

    const query = {
      ships: "retaliator,hull-a",
      "modules.retaliator": "cargo-front",
      containers: "8x10",
    };
    await apply(query);

    expect(saved.props("currentQuery")).toEqual(query);
    expect(router.currentRoute.value.query).toEqual(query);
  });

  it("drops the modules a saved set leaves out", async () => {
    const { saved, apply } = await mountAt({
      ship: "retaliator",
      "modules.retaliator": "cargo-front",
    });

    await apply({ ship: "retaliator" });

    expect(saved.props("currentQuery")).toEqual({ ship: "retaliator" });
  });
});
