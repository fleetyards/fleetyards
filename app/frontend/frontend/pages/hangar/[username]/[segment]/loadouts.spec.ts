import type { QueryClient } from "@tanstack/vue-query";
import { flushPromises } from "@vue/test-utils";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { describe, expect, it, vi } from "vitest";
import { ModelProductionStatusEnum, type Vehicle } from "@/services/fyApi";
import Component from "./loadouts.vue";

const {
  updateLoadout,
  activateLoadout,
  deactivateLoadout,
  loadouts,
  mutation,
  openLoadoutModal,
} = vi.hoisted(() => ({
  activateLoadout: vi.fn(() => Promise.resolve()),
  deactivateLoadout: vi.fn(() => Promise.resolve()),
  openLoadoutModal: vi.fn(),
  mutation:
    (mutateAsync = vi.fn(() => Promise.resolve())) =>
    () => ({
      mutateAsync,
      isPending: ref(false),
    }),
  updateLoadout: vi.fn(() => Promise.resolve()),
  loadouts: [
    {
      id: "l1",
      name: "Hauler",
      kind: "fleetyards",
      active: true,
      public: false,
      items: [],
      createdAt: "2026-10-01T00:00:00Z",
      updatedAt: "2026-10-01T00:00:00Z",
    },
    {
      id: "l2",
      name: "Brawler",
      kind: "fleetyards",
      active: false,
      public: true,
      items: [],
      createdAt: "2026-10-01T00:00:00Z",
      updatedAt: "2026-10-01T00:00:00Z",
    },
    {
      id: "l3",
      name: "Erkul build",
      kind: "link",
      url: "https://www.erkul.games/loadout/abc",
      urlSource: "erkul",
      active: false,
      public: false,
      items: [],
      createdAt: "2026-10-01T00:00:00Z",
      updatedAt: "2026-10-01T00:00:00Z",
    },
  ],
}));

vi.mock("@/services/fyApi", async (importOriginal) => ({
  ...(await importOriginal<Record<string, unknown>>()),
  useVehicleLoadouts: () => ({ data: ref(loadouts), isLoading: ref(false) }),
  useCreateVehicleLoadout: mutation(),
  useUpdateVehicleLoadout: mutation(updateLoadout),
  useDestroyVehicleLoadout: mutation(),
  useActivateVehicleLoadout: mutation(activateLoadout),
  useDeactivateVehicleLoadout: mutation(deactivateLoadout),
  useModelSystemLoadouts: () => ({
    data: ref([
      {
        id: "s1",
        name: "Wikelo Sneak Special",
        kind: "fleetyards",
        system: true,
        active: false,
        public: true,
        items: [],
      },
    ]),
    isLoading: ref(false),
  }),
}));

// The desktop row, whose actions sit in the row rather than a menu.
vi.mock("@/shared/composables/useMobile", () => ({
  useMobile: () => ref(false),
}));

vi.mock("@/frontend/composables/useVehicleModals", () => ({
  useVehicleModals: () => ({ openLoadoutModal, openLoadoutView: vi.fn() }),
}));

vi.mock("@/frontend/composables/useFeatures", () => ({
  useFeatures: () => ({ isFeatureEnabled: () => true }),
}));

vi.mock("@/frontend/composables/useVehicleMutations", () => ({
  useVehicleMutations: () => ({ invalidateVehiclePage: vi.fn() }),
}));

const vehicle = {
  id: "v1",
  model: {
    name: "Scorpius",
    slug: "scorpius",
    productionStatus: ModelProductionStatusEnum.FLIGHT_READY,
  },
} as unknown as Vehicle;

describe("HangarVehicleLoadoutsPage", () => {
  it("marks the public loadouts and leads from a name to its page", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: { vehicle },
    });

    expect(wrapper.find("[data-test='loadout-public-l1']").exists()).toBe(
      false,
    );
    expect(wrapper.find("[data-test='loadout-public-l2']").exists()).toBe(true);
    expect(wrapper.find("[data-test='loadout-visibility-l1']").exists()).toBe(
      false,
    );
    expect(
      wrapper.get("[data-test='loadout-page-l2']").attributes("href"),
    ).toContain("/loadouts/l2/");

    const link = wrapper.get("[data-test='loadout-link-l3']");
    expect(link.attributes("href")).toBe("https://www.erkul.games/loadout/abc");
    expect(link.attributes("target")).toBe("_blank");

    expect(wrapper.get("[data-test='loadout-kind-l2']").text()).toBe(
      "Fleetyards",
    );
    expect(wrapper.get("[data-test='loadout-kind-l3']").text()).toBe("Erkul");
  });

  it("says the loadouts are shared by every ship of the model", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: { vehicle },
    });

    expect(wrapper.get("[data-test='loadouts-shared-hint']").text()).toContain(
      "Scorpius",
    );
  });

  it("starts a new loadout on a ship without modules, which still has parts to fit", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: { vehicle },
    });

    expect(
      wrapper
        .get("[data-test='loadouts-new-fleetyards']")
        .attributes("disabled"),
    ).toBeUndefined();
  });

  it("starts every new loadout in the editor, a linked build included", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: { vehicle },
    });

    expect(wrapper.find("[data-test='loadouts-add']").exists()).toBe(false);
    expect(wrapper.find("[data-test='loadouts-new-fleetyards']").exists()).toBe(
      true,
    );
  });

  it("edits every loadout in the editor rather than in the row", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: { vehicle },
    });

    expect(wrapper.find("[data-test='start-edit']").exists()).toBe(false);

    await wrapper.get("[data-test='loadout-edit-l2']").trigger("click");

    expect(openLoadoutModal).toHaveBeenCalledWith(
      vehicle,
      expect.objectContaining({ editable: true, loadoutId: "l2" }),
    );
  });

  it("gives every row the same buttons, a linked build viewed on its site", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: { vehicle },
    });

    expect(wrapper.find("[data-test='loadout-view-fitting-l2']").exists()).toBe(
      true,
    );
    expect(
      wrapper.get("[data-test='loadout-view-link-l3']").attributes("href"),
    ).toBe("https://www.erkul.games/loadout/abc");

    const active = wrapper.get("[data-test='loadout-activate-l1']");
    expect(active.attributes("disabled")).toBeDefined();
    expect(active.classes()).toContain("loadouts-page__activate--active");
    expect(
      wrapper.get("[data-test='loadout-activate-l2']").attributes("disabled"),
    ).toBeUndefined();
  });

  it("compares a loadout to the stock ship, but not a build on another site", async () => {
    const wrapper = await mountWithDefaults(Component, { props: { vehicle } });

    for (const id of ["l2", "s1"]) {
      expect(
        wrapper.get(`[data-test='loadout-compare-${id}']`).attributes("href"),
      ).toContain(`models=scorpius&models=scorpius:${id}`);
    }
    expect(
      wrapper.get("[data-test='loadout-compare-l3']").attributes("disabled"),
    ).toBeDefined();
  });

  it("switches visibility on the row where the editor is not available", async () => {
    updateLoadout.mockClear();

    const wrapper = await mountWithDefaults(Component, {
      props: {
        vehicle: {
          ...vehicle,
          model: {
            ...vehicle.model,
            productionStatus: ModelProductionStatusEnum.IN_CONCEPT,
          },
        } as Vehicle,
      },
    });

    expect(wrapper.find("[data-test='loadout-edit-l1']").exists()).toBe(false);
    const queryClient = wrapper.getCurrentComponent().appContext.provides
      .VUE_QUERY_CLIENT as QueryClient;
    queryClient.setQueryData(["vehicles", "v1", "loadouts"], loadouts);

    await wrapper.get("[data-test='loadout-visibility-l1']").trigger("click");
    await flushPromises();

    expect(updateLoadout).toHaveBeenCalledWith({
      vehicleId: "v1",
      id: "l1",
      data: { public: true },
    });
    // The row shows the answer before the refetch, so a second click turns
    // it back rather than sending the same value again.
    expect(
      (
        queryClient.getQueryData(["vehicles", "v1", "loadouts"]) as {
          id: string;
          public: boolean;
        }[]
      ).find(({ id }) => id === "l1")?.public,
    ).toBe(true);
  });

  it("takes a listed loadout off the page where the editor is not available", async () => {
    updateLoadout.mockClear();
    const listed = loadouts.find(({ id }) => id === "l1") as {
      listed?: boolean;
    };
    listed.listed = true;

    const wrapper = await mountWithDefaults(Component, {
      props: {
        vehicle: {
          ...vehicle,
          model: {
            ...vehicle.model,
            productionStatus: ModelProductionStatusEnum.IN_CONCEPT,
          },
        } as Vehicle,
      },
    });

    expect(wrapper.find("[data-test='loadout-unlist-l2']").exists()).toBe(
      false,
    );
    await wrapper.get("[data-test='loadout-unlist-l1']").trigger("click");
    await flushPromises();

    expect(updateLoadout).toHaveBeenCalledWith({
      vehicleId: "v1",
      id: "l1",
      data: { listed: false },
    });
    listed.listed = false;
  });

  it("lists what the game ships apart, to fly or to start from but not to edit", async () => {
    const wrapper = await mountWithDefaults(Component, { props: { vehicle } });

    const system = wrapper.get("[data-test='loadouts-system']");
    expect(system.text()).toContain("Wikelo Sneak Special");
    expect(system.find("[data-test='loadout-edit-s1']").exists()).toBe(false);
    expect(system.find("[data-test='destroy']").exists()).toBe(false);

    await system.get("[data-test='loadout-activate-s1']").trigger("click");
    expect(activateLoadout).toHaveBeenCalledWith({ vehicleId: "v1", id: "s1" });

    await system.get("[data-test='loadout-customize-s1']").trigger("click");
    expect(openLoadoutModal).toHaveBeenLastCalledWith(
      vehicle,
      expect.objectContaining({
        basedOn: expect.objectContaining({ id: "s1" }),
      }),
    );
  });

  it("keeps one the game dropped while the ship flies it, with a way back to stock", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: {
        vehicle: {
          ...vehicle,
          activeLoadout: { id: "s0", name: "Old Special", system: true },
        } as unknown as Vehicle,
      },
    });

    expect(wrapper.find("[data-test='loadout-active-s0']").exists()).toBe(true);
    await wrapper
      .get("[data-test='loadout-back-to-stock-s0']")
      .trigger("click");
    expect(deactivateLoadout).toHaveBeenCalledWith({
      vehicleId: "v1",
      id: "s0",
    });
  });
});
