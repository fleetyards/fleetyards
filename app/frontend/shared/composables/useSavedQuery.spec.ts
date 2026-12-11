import { flushPromises, mount } from "@vue/test-utils";
import { createPinia, setActivePinia } from "pinia";
import { beforeEach, describe, expect, it } from "vitest";
import {
  createMemoryHistory,
  createRouter,
  type LocationQuery,
} from "vue-router";
import { useFiltersStore } from "@/shared/stores/filters";
import { useSavedQuery } from "./useSavedQuery";

const mountAt = async (
  address: string,
  query?: () => LocationQuery | undefined,
  saved: ReturnType<typeof useFiltersStore>["savedFilters"] = {},
) => {
  const pinia = createPinia();
  setActivePinia(pinia);
  useFiltersStore().savedFilters = saved;

  const router = createRouter({
    history: createMemoryHistory(),
    routes: [
      { path: "/tool", component: { template: "<div />" } },
      { path: "/other", component: { template: "<div />" } },
    ],
  });
  await router.push(address);

  mount(
    defineComponent({
      setup() {
        const route = useRoute();
        useSavedQuery(query ?? (() => ({ ...route.query })));

        return () => null;
      },
    }),
    { global: { plugins: [pinia, router] } },
  );
  await flushPromises();

  return { router, store: useFiltersStore() };
};

describe("useSavedQuery", () => {
  beforeEach(() => localStorage.clear());

  it("remembers the query it opens on and every change to it", async () => {
    const { router, store } = await mountAt("/tool?ship=arrow");

    expect(store.savedFilters["/tool"].query).toEqual({ ship: "arrow" });

    await router.replace({ query: { ship: "gladius" } });
    await flushPromises();

    expect(store.savedFilters["/tool"].query).toEqual({ ship: "gladius" });
  });

  it("forgets it once the query is cleared", async () => {
    const { router, store } = await mountAt("/tool?ship=arrow");

    await router.replace("/tool");
    await flushPromises();

    expect(store.savedFilters).toEqual({});
  });

  it("takes a key cleared to undefined for no key at all", async () => {
    const current = ref<LocationQuery>({ ship: "arrow", budget: "500" });
    const { store } = await mountAt("/tool", () => current.value);

    current.value = {
      ship: "arrow",
      budget: undefined,
    } as unknown as LocationQuery;
    await flushPromises();

    expect(Object.keys(store.savedFilters["/tool"].query)).toEqual(["ship"]);

    current.value = { ship: undefined } as unknown as LocationQuery;
    await flushPromises();

    expect(store.savedFilters).toEqual({});
  });

  it("remembers neither view state nor an open modal", async () => {
    const { store } = await mountAt("/tool?ship=arrow&view=x&modal=support");

    expect(store.savedFilters["/tool"].query).toEqual({ ship: "arrow" });
  });

  it("forgets nothing on arriving without a query of its own", async () => {
    const { store } = await mountAt("/tool?utm_source=x", () => ({}), {
      "/tool": { query: { ship: "gladius" }, viewKeys: [] },
    });

    expect(store.savedFilters["/tool"].query).toEqual({ ship: "gladius" });
  });

  it("keeps what it remembered while there is nothing to say", async () => {
    const current = ref<LocationQuery | undefined>({ ship: "arrow" });
    const { store } = await mountAt("/tool", () => current.value);

    current.value = undefined;
    await flushPromises();

    expect(store.savedFilters["/tool"].query).toEqual({ ship: "arrow" });
  });

  it("does not take the next page's query for its own", async () => {
    const { router, store } = await mountAt("/tool?ship=arrow");

    await router.push("/other?page=2");
    await flushPromises();

    expect(Object.keys(store.savedFilters)).toEqual(["/tool"]);
    expect(store.savedFilters["/tool"].query).toEqual({ ship: "arrow" });
  });
});
