import { flushPromises } from "@vue/test-utils";
import { afterEach, describe, expect, it, vi } from "vitest";
import { createMemoryHistory, createRouter } from "vue-router";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { useComlink } from "@/shared/composables/useComlink";
import Component from "./cargo-grids.vue";

const { stub, mocked } = vi.hoisted(() => ({
  stub: (name: string) => ({
    default: { name, props: ["currentQuery", "navigate"], template: "<div />" },
  }),
  mocked: { model: undefined as unknown },
}));

vi.mock("@/services/fyApi", async (importOriginal) => ({
  ...(await importOriginal<Record<string, unknown>>()),
  useModel: () => ({
    data: ref(mocked.model),
    isLoading: ref(false),
    isPlaceholderData: ref(false),
  }),
  useModelModules: () => ({ data: ref(), isLoading: ref(false) }),
}));

// One hold that takes two rows of 32 SCU crates.
const freelancer = {
  name: "Freelancer",
  slug: "freelancer",
  media: {},
  cargoHolds: [
    {
      name: "hold",
      capacity: 64,
      dimensions: { x: 10, y: 5, z: 2.5 },
      maxContainerSize: { size: 32, dimensions: { x: 10, y: 2.5, z: 2.5 } },
      limits: {
        min: { dimensions: { x: 1.25, y: 1.25, z: 1.25 }, capacity: 1 },
        max: { dimensions: { x: 10, y: 2.5, z: 2.5 }, capacity: 32 },
      },
    },
  ],
};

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
      {
        path: "/ships/:slug",
        name: "ship",
        component: { template: "<div />" },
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

  return { router, saved, apply, wrapper };
};

describe("pages/tools/cargo-grids", () => {
  afterEach(() => {
    mocked.model = undefined;
  });

  it("fills the first ship when nothing is loaded", async () => {
    mocked.model = freelancer;
    const { router } = await mountAt({ ship: "freelancer" });
    await flushPromises();

    expect(router.currentRoute.value.query).toEqual({
      ship: "freelancer",
      containers: "32x2",
    });
  });

  it("asks nothing of the next ship for a filled hold", async () => {
    mocked.model = freelancer;
    const { wrapper } = await mountAt({ ship: "freelancer" });
    await flushPromises();

    const opened = vi.fn();
    const off = useComlink().on("open-modal", opened);
    await wrapper.find("[data-test='cargo-grid-add-ships']").trigger("click");
    off();

    expect(opened.mock.calls[0][0].props.containerFit).toEqual({});
  });

  it("offers the next ships a load that was entered", async () => {
    mocked.model = freelancer;
    const { wrapper } = await mountAt({
      ship: "freelancer",
      containers: "8x1",
    });
    await flushPromises();

    const opened = vi.fn();
    const off = useComlink().on("open-modal", opened);
    await wrapper.find("[data-test='cargo-grid-add-ships']").trigger("click");
    off();

    expect(opened.mock.calls[0][0].props.containerFit).toEqual({ 8: 1 });
  });

  it("keeps the load a link arrives with", async () => {
    mocked.model = freelancer;
    const { router } = await mountAt({
      ship: "freelancer",
      containers: "8x1",
    });
    await flushPromises();

    expect(router.currentRoute.value.query.containers).toBe("8x1");
  });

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
