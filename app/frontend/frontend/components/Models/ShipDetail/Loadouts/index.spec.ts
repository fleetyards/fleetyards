import { flushPromises } from "@vue/test-utils";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { afterEach, describe, expect, it, vi } from "vitest";
import { ref } from "vue";
import { createRouter, createWebHashHistory } from "vue-router";
import type { ModelExtended } from "@/services/fyApi";
import Component from "./index.vue";

// Reactive, so the page sees a session that signs in after it mounted.
const { comlinkEmit, signedIn, loadouts, takeDraft } = await vi.hoisted(
  async () => {
    const { ref } = await import("vue");

    return {
      takeDraft: vi.fn(),
      comlinkEmit: vi.fn(),
      signedIn: ref(true),
      loadouts: {
        value: [
          { id: "l1", name: "Hauler", kind: "fleetyards" },
          {
            id: "l2",
            name: "Planned elsewhere",
            kind: "link",
            url: "https://example.test/build",
          },
        ] as unknown[],
      },
    };
  },
);

vi.mock("@/frontend/stores/loadoutDraft", async (importOriginal) => ({
  ...(await importOriginal<Record<string, unknown>>()),
  useLoadoutDraftStore: () => ({ take: takeDraft }),
}));

vi.mock("@/services/fyApi", async (importOriginal) => ({
  ...(await importOriginal<Record<string, unknown>>()),
  useLoadouts: () => ({
    data: ref(loadouts.value),
    isPending: ref(false),
    isLoading: ref(false),
  }),
  usePublicLoadout: (id: { value: string }) => ({
    data: ref(
      id.value === "p1"
        ? {
            id: "p1",
            name: "Bounty fit",
            model: { id: "model-1" },
            owner: { username: "ada", publicHangar: false },
          }
        : undefined,
    ),
    isError: ref(id.value === "gone"),
  }),
  useModelSystemLoadouts: () => ({
    data: ref([{ id: "s1", name: "Teach's Special", system: true, items: [] }]),
    isLoading: ref(false),
  }),
}));

vi.mock("@/shared/composables/useComlink", () => ({
  useComlink: () => ({ emit: comlinkEmit, on: vi.fn(), off: vi.fn() }),
}));

vi.mock("@/frontend/stores/session", async (importOriginal) => {
  const actual =
    await importOriginal<typeof import("@/frontend/stores/session")>();

  return {
    ...actual,
    useSessionStore: () =>
      new Proxy(actual.useSessionStore(), {
        get: (store, key) =>
          key === "isAuthenticated" ? signedIn.value : Reflect.get(store, key),
      }),
  };
});

const model = (productionStatus = "flight-ready") =>
  ({
    id: "model-1",
    slug: "retaliator",
    name: "Retaliator",
    productionStatus,
  }) as unknown as ModelExtended;

const openMenu = async (
  wrapper: Awaited<ReturnType<typeof mountWithDefaults>>,
) => wrapper.get("[data-test='ship-detail-loadouts'] button").trigger("click");

// The menu is teleported to the body.
const menuItem = (testId: string) =>
  document.body.querySelector<HTMLElement>(`[data-test='${testId}']`);

const clickItem = async (testId: string) => {
  menuItem(testId)?.click();
  await flushPromises();
};

const openedProps = () =>
  (comlinkEmit.mock.calls.at(-1)?.[1] as { props: Record<string, unknown> })
    .props;

afterEach(() => {
  signedIn.value = true;
  comlinkEmit.mockClear();
  takeDraft.mockReset();
});

describe("ShipDetailLoadouts", () => {
  it("opens the editor on the model, for a new loadout or a saved one", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: { model: model() },
    });
    await openMenu(wrapper);

    await clickItem("ship-detail-loadouts-new");
    await openMenu(wrapper);
    expect(openedProps()).toMatchObject({
      model: { slug: "retaliator" },
      editable: true,
      newLoadout: true,
    });

    await clickItem("ship-detail-loadout-l1");
    expect(openedProps()).toMatchObject({ loadoutId: "l1", newLoadout: false });
    await openMenu(wrapper);

    expect(menuItem("ship-detail-loadout-l2")?.getAttribute("href")).toBe(
      "https://example.test/build",
    );
    wrapper.unmount();
  });

  it("offers a visitor a loadout to try", async () => {
    signedIn.value = false;
    const wrapper = await mountWithDefaults(Component, {
      props: { model: model() },
    });
    await openMenu(wrapper);

    expect(menuItem("ship-detail-loadouts-new")?.textContent).toContain(
      "Try a loadout",
    );
    wrapper.unmount();
  });

  it("offers nothing on a ship nobody flies yet", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: { model: model("in-concept") },
    });

    expect(wrapper.find("[data-test='ship-detail-loadouts']").exists()).toBe(
      false,
    );
  });

  it("opens the fitting kept for this ship once the reader is signed in", async () => {
    signedIn.value = false;
    const draft = {
      fittedModules: { hardpoint_module: "m1" },
      fittedComponents: {},
      craftedComponents: {},
    };
    takeDraft.mockReturnValue(draft);
    const wrapper = await mountWithDefaults(Component, {
      props: { model: model() },
    });
    await flushPromises();

    expect(takeDraft).not.toHaveBeenCalled();

    signedIn.value = true;
    await flushPromises();

    expect(takeDraft).toHaveBeenCalledWith("retaliator");
    expect(openedProps()).toMatchObject({ draft, newLoadout: true });
    wrapper.unmount();
  });

  it("starts a loadout from one the game ships, signed in or not", async () => {
    signedIn.value = false;
    const wrapper = await mountWithDefaults(Component, {
      props: { model: model() },
    });
    await openMenu(wrapper);

    menuItem("ship-detail-system-loadout-s1")?.click();

    expect(comlinkEmit).toHaveBeenLastCalledWith(
      "open-modal",
      expect.objectContaining({
        props: expect.objectContaining({
          loadoutId: undefined,
          basedOn: expect.objectContaining({ id: "s1", system: true }),
        }),
      }),
    );
    signedIn.value = true;
  });

  it.each([
    ["one a contract rewards", "s1", { basedOn: { id: "s1" } }],
    ["one another player listed", "p1", { basedOn: { id: "p1" } }],
    ["the reader's own", "l1", { loadoutId: "l1", basedOn: undefined }],
  ])("opens the loadout a link names, once: %s", async (_, id, opened) => {
    const page = { template: "<div />" };
    const router = createRouter({
      history: createWebHashHistory(),
      routes: [
        { path: "/", name: "home", component: page },
        { path: "/compare", name: "compare", component: page },
        { path: "/loadouts", name: "loadouts", component: page },
      ],
    });
    await router.push({ path: "/", query: { loadout: id, tab: "x" } });

    const wrapper = await mountWithDefaults(Component, {
      props: { model: model() },
      plugins: [router],
    });

    expect(openedProps()).toMatchObject(opened);
    expect(comlinkEmit).toHaveBeenCalledTimes(1);
    expect(router.currentRoute.value.query).toEqual({ tab: "x" });
    wrapper.unmount();
  });

  it("leads to what players listed for the ship", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: { model: model() },
    });
    await openMenu(wrapper);

    expect(
      menuItem("ship-detail-loadouts-listed")?.getAttribute("href"),
    ).toContain("/loadouts/?modelSlugEq=retaliator");
    wrapper.unmount();
  });
});
