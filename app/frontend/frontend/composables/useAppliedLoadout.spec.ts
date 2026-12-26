import { beforeEach, describe, expect, it, vi } from "vitest";
import { effectScope, nextTick, ref } from "vue";
import type { ModelExtended } from "@/services/fyApi";
import type { SystemLoadout } from "@/frontend/composables/useSystemLoadouts";
import { useAppliedLoadout } from "./useAppliedLoadout";

const { own, system, fitting } = await vi.hoisted(async () => {
  const { ref } = await import("vue");
  const query = () => ({
    data: ref<unknown[] | undefined>(),
    isLoading: ref(false),
    isPlaceholderData: ref(false),
  });

  return {
    own: query(),
    system: query(),
    fitting: {
      hardpoints: ref<unknown[] | undefined>([{ id: "fitted" }]),
      changed: ref(new Set()),
      crafted: ref(new Set()),
      changesFromStock: ref([{ key: "dps" }]),
      modelModules: ref([
        { id: "m1", metrics: { cargo: 8 }, cargoHolds: [{ capacity: 8 }] },
      ]),
      tree: ref([]),
      loading: ref(false),
    },
  };
});

vi.mock("@/services/fyApi", async (importOriginal) => ({
  ...(await importOriginal<Record<string, unknown>>()),
  useLoadoutSlots: () => own,
  useModelSystemLoadoutSlots: () => system,
}));

vi.mock("@/frontend/composables/useLoadoutFitting", () => ({
  useLoadoutFitting: () => fitting,
}));

const model = {
  slug: "retaliator",
  speeds: { scmSpeed: 200 },
  metrics: { cargo: 2 },
  cargoHolds: [{ capacity: 2 }],
} as unknown as ModelExtended;

const loadout = (attributes: Partial<SystemLoadout> = {}) =>
  ({
    id: "l1",
    system: false,
    items: [{ slotPath: "front", itemType: "ModelModule", itemId: "m1" }],
    ...attributes,
  }) as SystemLoadout;

const applied = (wanted?: SystemLoadout) => {
  const shown = ref(wanted);

  return effectScope().run(() => useAppliedLoadout(model, shown))!;
};

beforeEach(() => {
  [own, system].forEach((query) => {
    query.data.value = undefined;
    query.isLoading.value = false;
    query.isPlaceholderData.value = false;
  });
});

describe("useAppliedLoadout", () => {
  it("is the stock ship without a loadout", () => {
    const { ship, fitting: shown, loading, failed } = applied();

    expect(ship.value).toEqual(model);
    expect(shown.value).toBeUndefined();
    expect(loading.value).toBe(false);
    expect(failed.value).toBe(false);
  });

  it("is the ship with the loadout's parts and modules once they are in", () => {
    own.data.value = [];
    const { ship, fitting: shown } = applied(loadout());

    expect(shown.value).toEqual([{ id: "fitted" }]);
    expect(ship.value.metrics.cargo).toBe(10);
    expect(ship.value.cargoHolds).toHaveLength(2);
  });

  it("stays the stock ship while the last loadout's slots stand in", async () => {
    own.data.value = [];
    own.isPlaceholderData.value = true;
    const { ship, fitting: shown, loading } = applied(loadout());

    expect(loading.value).toBe(true);
    expect(shown.value).toBeUndefined();
    expect(ship.value).toEqual(model);

    own.isPlaceholderData.value = false;
    await nextTick();
    expect(loading.value).toBe(false);
    expect(shown.value).toBeDefined();
  });

  it("reads a loadout the game ships from the model", () => {
    system.data.value = [];

    expect(
      applied(loadout({ id: "s1", system: true })).fitting.value,
    ).toBeDefined();
  });

  it("says when a loadout cannot be read", () => {
    const { failed, loading } = applied(loadout());

    expect(loading.value).toBe(false);
    expect(failed.value).toBe(true);
  });
});
