import { flushPromises, mount } from "@vue/test-utils";

const response = vi.hoisted(() => ({
  params: undefined as unknown,
  fetching: false,
  items: [] as unknown[],
  total: 0,
  error: false,
  paused: false,
  placeholder: false,
  refetch: vi.fn(),
}));

vi.mock("@/services/fyApi", async (importOriginal) => ({
  ...(await importOriginal<object>()),
  useModelOptions: (params: unknown) => {
    response.params = params;
    return {
      data: computed(() => ({
        items: response.items,
        meta: { pagination: { totalCount: response.total } },
      })),
      isFetching: ref(response.fetching),
      isError: ref(response.error),
      isPaused: ref(response.paused),
      isPlaceholderData: ref(response.placeholder),
      refetch: response.refetch,
    };
  },
}));

vi.mock("@/shared/composables/useI18n", () => ({
  useI18n: () => ({ t: (key: string) => key, tExists: () => false }),
}));

import Search from "./index.vue";

const scrollIntoView = vi.fn();

const option = (slug: string) => ({
  id: slug,
  slug,
  name: slug,
  media: {},
  manufacturer: { name: "Drake" },
});

const mountSearch = (props: Record<string, unknown> = {}) =>
  mount(Search, {
    props: { taken: [], ...props },
    global: { directives: { Tooltip: {} } },
  });

const type = async (wrapper: ReturnType<typeof mountSearch>, text: string) => {
  const input = wrapper.find("input");
  await input.trigger("focusin");
  await input.setValue(text);
  await wrapper.setProps({ modelValue: text });
  await vi.advanceTimersByTimeAsync(250);
  await flushPromises();
  return input;
};

beforeEach(() => {
  vi.useFakeTimers();
  response.items = [option("cutter"), option("caterpillar"), option("corsair")];
  response.fetching = false;
  response.total = 3;
  response.error = false;
  response.paused = false;
  response.placeholder = false;
  response.refetch.mockReset();
  scrollIntoView.mockReset();
  Element.prototype.scrollIntoView = scrollIntoView;
});

afterEach(() => {
  vi.useRealTimers();
});

describe("CargoGridsModelsSearch", () => {
  it("lists nothing until there is enough to search for", async () => {
    const wrapper = mountSearch();
    await type(wrapper, "c");

    expect(
      wrapper.find("[data-test='cargo-grid-search-results']").exists(),
    ).toBe(false);
  });

  it("adds the ship clicked on and clears the field", async () => {
    const wrapper = mountSearch();
    await type(wrapper, "ca");

    await wrapper
      .find("[data-test='cargo-grid-search-result-caterpillar']")
      .trigger("click");

    expect(wrapper.emitted("add")).toEqual([["caterpillar"]]);
    expect(wrapper.emitted("update:modelValue")?.at(-1)).toEqual([""]);
  });

  it("adds by keyboard, past the ships already on the grid", async () => {
    const wrapper = mountSearch({ taken: ["cutter"] });
    const input = await type(wrapper, "ca");

    await input.trigger("keydown", { key: "ArrowDown" });
    await input.trigger("keydown", { key: "Enter" });

    expect(wrapper.emitted("add")).toEqual([["corsair"]]);
  });

  it("does not add a ship already on the grid", async () => {
    const wrapper = mountSearch({ taken: ["cutter"] });
    await type(wrapper, "cu");

    await wrapper
      .find("[data-test='cargo-grid-search-result-cutter']")
      .trigger("click");

    expect(wrapper.emitted("add")).toBeUndefined();
  });

  it("adds nothing on Enter before the search has answered", async () => {
    response.fetching = true;
    const wrapper = mountSearch();
    const input = await type(wrapper, "ca");

    await input.trigger("keydown", { key: "Enter" });

    expect(wrapper.emitted("add")).toBeUndefined();
  });

  it("only looks for ships the load fits into", async () => {
    const wrapper = mountSearch({ containerFit: { "32": 3 } });
    await type(wrapper, "ca");

    expect(unref(response.params as never)).toMatchObject({
      containerFit: { "32": 3 },
      q: { withCargoGrids: true, searchCont: "ca" },
    });
  });

  it("puts the ships named like the search first", async () => {
    const wrapper = mountSearch();
    const input = await type(wrapper, "cat");

    await input.trigger("keydown", { key: "Enter" });

    expect(wrapper.emitted("add")).toEqual([["caterpillar"]]);
  });

  it("scrolls to the ship stepped to", async () => {
    const wrapper = mountSearch();
    const input = await type(wrapper, "c");
    await type(wrapper, "ca");
    scrollIntoView.mockClear();

    await input.trigger("keydown", { key: "ArrowDown" });
    await flushPromises();

    expect(scrollIntoView).toHaveBeenCalled();
  });

  it("tries a failed search again on Enter", async () => {
    response.error = true;
    response.items = [];
    const wrapper = mountSearch();
    const input = await type(wrapper, "ca");

    await input.trigger("keydown", { key: "Enter" });

    expect(response.refetch).toHaveBeenCalled();
  });

  it("offers no earlier matches while offline", async () => {
    response.paused = true;
    response.placeholder = true;
    const wrapper = mountSearch();
    const input = await type(wrapper, "ca");

    await input.trigger("keydown", { key: "Enter" });

    expect(
      wrapper.find("[data-test='cargo-grid-search-failed']").exists(),
    ).toBe(true);
    expect(wrapper.emitted("add")).toBeUndefined();
  });

  it("opens the picker for the matches it does not show", async () => {
    response.total = 30;
    const wrapper = mountSearch();
    await type(wrapper, "ca");

    await wrapper.find("[data-test='cargo-grid-search-more']").trigger("click");

    expect(wrapper.emitted("browse")).toHaveLength(1);
  });
});
