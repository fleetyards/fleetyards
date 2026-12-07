import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { flushPromises } from "@vue/test-utils";
import {
  createMemoryHistory,
  createRouter,
  type RouteLocationRaw,
} from "vue-router";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import Component from "./index.vue";

const displayInfo = vi.fn();

vi.mock("@/shared/composables/useAppNotifications", () => ({
  useAppNotifications: () => ({ displayInfo }),
}));

vi.mock("@/services/fyApi", async (importOriginal) => {
  const original = await importOriginal<typeof import("@/services/fyApi")>();
  const { ref } = await import("vue");

  return {
    ...original,
    useSavedFilters: () => ({
      data: ref([
        {
          id: "1",
          path: "/hangar",
          name: "Anvil",
          query: "manufacturerIn=anvl",
          createdAt: "",
          updatedAt: "",
        },
        {
          id: "2",
          path: "/hangar",
          name: "Old",
          query: "nameCont=Arrow&removedEq=true",
          createdAt: "",
          updatedAt: "",
        },
      ]),
    }),
  };
});

const makeRouter = async (query: Record<string, string> = {}) => {
  const router = createRouter({
    history: createMemoryHistory(),
    routes: [{ path: "/hangar", name: "hangar", component: { template: "" } }],
  });

  await router.push({ path: "/hangar", query });

  return router;
};

const mount = async ({
  authenticated = true,
  currentQuery = {},
  routeQuery = {},
}: {
  authenticated?: boolean;
  currentQuery?: Record<string, string | string[]>;
  routeQuery?: Record<string, string>;
} = {}) => {
  const router = await makeRouter(routeQuery);

  const wrapper = await mountWithDefaults(Component, {
    props: {
      fields: { keys: ["manufacturerIn", "nameCont"], listKeys: [] },
      currentQuery,
      viewKeys: ["fleetchart"],
      navigate: async (to: RouteLocationRaw) => {
        await router.push(to);
      },
    },
    initialState: { session: { authenticated } },
    plugins: [router],
    attachTo: document.body,
  });

  await wrapper.find('[data-test="saved-filters-toggle"]').trigger("click");
  await flushPromises();

  return { wrapper, router };
};

const item = (name: string) =>
  document.body.querySelector<HTMLElement>(
    `[data-test="saved-filter-${name}"]`,
  );

describe("FilteredListSavedFilters", () => {
  beforeEach(() => {
    displayInfo.mockClear();
  });

  afterEach(() => {
    document.body.innerHTML = "";
  });

  it("offers nothing to a visitor who is not signed in", async () => {
    const router = await makeRouter();
    const wrapper = await mountWithDefaults(Component, {
      props: {
        fields: { keys: ["nameCont"], listKeys: [] },
        currentQuery: {},
        navigate: async () => {},
      },
      initialState: { session: { authenticated: false } },
      plugins: [router],
    });

    expect(wrapper.find('[data-test="saved-filters"]').exists()).toBe(false);
  });

  it("applies a set and keeps the view the list is in", async () => {
    const { router } = await mount({ routeQuery: { view: "table" } });

    item("Anvil")?.click();
    await flushPromises();

    expect(router.currentRoute.value.query).toEqual({
      manufacturerIn: ["anvl"],
      view: "table",
    });
    expect(displayInfo).not.toHaveBeenCalled();
  });

  it("leaves out filters the list no longer has, and says so", async () => {
    const { router } = await mount();

    item("Old")?.click();
    await flushPromises();

    expect(router.currentRoute.value.query).toEqual({ nameCont: "Arrow" });
    expect(displayInfo).toHaveBeenCalledTimes(1);
  });

  it("marks the set the list is showing", async () => {
    await mount({ currentQuery: { manufacturerIn: ["anvl"] } });

    expect(item("Anvil")?.className).toContain("active");
    expect(item("Old")?.className).not.toContain("active");
  });

  it("only saves when there is a filter the list still takes", async () => {
    await mount({ currentQuery: { removedEq: "true" } });

    expect(
      document.body
        .querySelector('[data-test="saved-filters-save"]')
        ?.hasAttribute("disabled"),
    ).toBe(true);
  });
});
