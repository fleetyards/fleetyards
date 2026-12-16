import { flushPromises } from "@vue/test-utils";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { afterEach, describe, expect, it, vi } from "vitest";
import type { ModelExtended } from "@/services/fyApi";
import Component from "./index.vue";

const { comlinkEmit, routerReplace, signedIn, query, loadouts, takeDraft } =
  vi.hoisted(() => ({
    takeDraft: vi.fn(),
    comlinkEmit: vi.fn(),
    routerReplace: vi.fn(),
    signedIn: { value: true },
    query: { value: {} as Record<string, string> },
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
  }));

vi.mock("@/frontend/stores/loadoutDraft", async (importOriginal) => ({
  ...(await importOriginal<Record<string, unknown>>()),
  useLoadoutDraftStore: () => ({ take: takeDraft }),
}));

vi.mock("@/services/fyApi", async (importOriginal) => ({
  ...(await importOriginal<Record<string, unknown>>()),
  useLoadouts: () => ({ data: ref(loadouts.value), isPending: ref(false) }),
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

vi.mock("vue-router", async (importOriginal) => ({
  ...(await importOriginal<Record<string, unknown>>()),
  useRoute: () => ({ path: "/ships/retaliator/", query: query.value }),
  useRouter: () => ({ replace: routerReplace }),
}));

const model = (productionStatus = "flight-ready") =>
  ({
    id: "model-1",
    slug: "retaliator",
    name: "Retaliator",
    productionStatus,
  }) as unknown as ModelExtended;

const openMenu = async (wrapper: Awaited<ReturnType<typeof mountWithDefaults>>) =>
  wrapper.get("[data-test='ship-detail-loadouts'] button").trigger("click");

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
  query.value = {};
  comlinkEmit.mockClear();
  routerReplace.mockClear();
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

  it("opens the fitting kept before signing in, and stops asking for it", async () => {
    query.value = { loadout: "draft" };
    const draft = {
      fittedModules: { hardpoint_module: "m1" },
      fittedComponents: {},
      craftedComponents: {},
    };
    takeDraft.mockReturnValueOnce(draft);
    const wrapper = await mountWithDefaults(Component, {
      props: { model: model() },
    });
    await flushPromises();

    expect(takeDraft).toHaveBeenCalledWith("retaliator");
    expect(openedProps()).toMatchObject({ draft, newLoadout: true });
    expect(routerReplace).toHaveBeenCalledWith({ query: {} });
    wrapper.unmount();
  });
});
