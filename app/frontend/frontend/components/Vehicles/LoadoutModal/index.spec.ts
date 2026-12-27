import type { QueryClient } from "@tanstack/vue-query";
import { flushPromises } from "@vue/test-utils";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { ref } from "vue";
import type { ModelModule, Vehicle } from "@/services/fyApi";
import Component from "./index.vue";
import { categoryIcon } from "@/frontend/components/Models/Hardpoints/categoryIcon";

const modules = ref<{ items: ModelModule[] }>({
  items: [
    {
      id: "m1",
      name: "Cargo Module",
      slug: "cargo",
      slot: "hardpoint_module",
      metrics: { cargo: 32 },
    },
    {
      id: "m2",
      name: "Combat Module",
      slug: "combat",
      slot: "hardpoint_module",
    },
  ] as unknown as ModelModule[],
});

const loadouts = ref<unknown[]>([]);

const paints = ref<unknown[]>([]);

// The tab strip scrolls its active tab into view after a render, which jsdom
// cannot; on Element, so a spec that stubs and restores HTMLElement's own does
// not take it away from a scroll still pending.
Element.prototype.scrollTo = vi.fn();

// The paint cards load their pictures as they come into view.
vi.stubGlobal(
  "IntersectionObserver",
  vi.fn(function () {
    return { observe: vi.fn(), unobserve: vi.fn(), disconnect: vi.fn() };
  }),
);

const hullSlots = ref<unknown[]>([]);
const savedSlots = ref<unknown[]>([]);
const loadoutProblems = ref<unknown[]>([]);
const gameOnlyProblems = ref<unknown[]>([]);
const componentOptions = ref<unknown[]>([]);
const optionsStale = ref(false);
let optionsParams: () => Record<string, unknown> = () => ({});
const modelHardpoints = ref<unknown[]>([]);
const recipes = ref<{ items: unknown[] }>({ items: [] });
const RECIPE = {
  id: "bp",
  slug: "bp-gun",
  costSlots: [
    {
      position: 0,
      name: "Frame",
      options: [],
      modifiers: [
        {
          propertyKey: "gpp_health_maxhealth",
          name: "Integrity",
          ramp: "linear",
          startQuality: 0,
          endQuality: 1000,
          modifierAtStart: 0.9,
          modifierAtEnd: 1.1,
          baseValue: 110,
        },
        {
          propertyKey: "gpp_itemresource_coolantgeneration",
          name: "Coolant Rating",
          ramp: "linear",
          startQuality: 0,
          endQuality: 1000,
          modifierAtStart: 0.8,
          modifierAtEnd: 1.2,
          baseValue: 100,
        },
      ],
    },
    { position: 1, name: "Barrel", options: [], modifiers: [] },
  ],
};

const hardpointsPending = ref(false);

const resolved = () => ({
  isPending: ref(false),
  isFetching: ref(false),
  isLoading: ref(false),
  isRefetching: ref(false),
  isError: ref(false),
  error: ref(undefined),
});

const createVehicleLoadout = vi.fn((..._args: unknown[]) =>
  Promise.resolve({ id: "new" }),
);
const updateVehicleLoadout = vi.fn((..._args: unknown[]) =>
  Promise.resolve({}),
);
const activateVehicleLoadout = vi.fn((..._args: unknown[]) =>
  Promise.resolve({}),
);
const createLoadout = vi.fn((..._args: unknown[]) =>
  Promise.resolve({ id: "new" }),
);
const updateLoadout = vi.fn((..._args: unknown[]) => Promise.resolve({}));
const loadoutsParams = vi.fn();

const signedIn = ref(true);
const routerPush = vi.fn();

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
  useRouter: () => ({ push: routerPush }),
  useRoute: () => ({ path: "/ships/retaliator/", query: {} }),
}));

// Partial: the row and the contents summary reach for real enums from here.
const ownedComponents = ref<unknown[]>([]);
let ownedEnabled: (() => boolean) | undefined;

vi.mock("@/services/fyApi", async (importOriginal) => ({
  ...(await importOriginal<Record<string, unknown>>()),
  useModelModules: () => ({ data: modules, ...resolved() }),
  useModelPaints: () => ({ data: paints, ...resolved() }),
  useVehicleLoadouts: () => ({ data: loadouts, ...resolved() }),
  useLoadouts: (params: unknown) => {
    loadoutsParams(params);

    return { data: loadouts, ...resolved() };
  },
  useLoadoutSlots: () => ({ data: savedSlots, ...resolved() }),
  useLoadoutProblems: () => ({ data: loadoutProblems, ...resolved() }),
  useModelLoadoutSlots: () => ({ data: hullSlots, ...resolved() }),
  useVehicleLoadoutSlots: () => ({ data: savedSlots, ...resolved() }),
  useVehicleLoadoutProblems: () => ({ data: loadoutProblems, ...resolved() }),
  usePublicLoadoutSlots: () => ({ data: ref([]), ...resolved() }),
  usePublicLoadoutProblems: () => ({
    data: ref([{ slotPath: "hardpoint_gone", code: "slot_unknown" }]),
    ...resolved(),
  }),
  useModelSystemLoadoutSlots: () => ({ data: ref([]), ...resolved() }),
  useModelSystemLoadoutProblems: () => ({
    data: gameOnlyProblems,
    ...resolved(),
  }),
  useModelHardpoints: () => ({
    data: modelHardpoints,
    ...resolved(),
    isPending: hardpointsPending,
  }),
  useHardpointLoadoutOptions: (
    _id: unknown,
    params: () => Record<string, unknown>,
  ) => {
    optionsParams = params;

    return {
      data: componentOptions,
      ...resolved(),
      isPlaceholderData: optionsStale,
    };
  },
  useHangarOwnedComponents: (options: {
    query: { enabled: () => boolean };
  }) => {
    ownedEnabled = options.query.enabled;

    return { data: ownedComponents, ...resolved() };
  },
  useBlueprints: () => ({ data: recipes, ...resolved() }),
  useBlueprint: () => ({ data: ref(RECIPE), ...resolved() }),
  getBlueprintQueryOptions: (slug: string) => ({
    queryKey: ["blueprints", slug],
    queryFn: () => Promise.resolve(RECIPE),
  }),
  createVehicleLoadout: (...args: unknown[]) => createVehicleLoadout(...args),
  updateVehicleLoadout: (...args: unknown[]) => updateVehicleLoadout(...args),
  activateVehicleLoadout: (...args: unknown[]) =>
    activateVehicleLoadout(...args),
  createLoadout: (...args: unknown[]) => createLoadout(...args),
  updateLoadout: (...args: unknown[]) => updateLoadout(...args),
}));

// The real preview draws nothing without a hull to load, and with it the
// toggles it carries in its viewer's bar.
vi.mock("@/frontend/components/Loadout/Preview/index.vue", () => ({
  default: {
    name: "LoadoutPreview",
    props: [
      "modelSlug",
      "slots",
      "variant",
      "interactive",
      "zoomable",
      "pickable",
      "insets",
      "servicingAreas",
      "highlightedArea",
      "cargoGrids",
      "doorsOpen",
      "painted",
      "paintId",
      "ownPaintIds",
      "testId",
    ],
    emits: [
      "available",
      "absent",
      "select",
      "point",
      "servicingAreas",
      "overlays",
    ],
    template: '<div :data-test="testId"><slot name="actions" /></div>',
  },
}));

vi.mock("@/frontend/composables/useMaterialStock", () => ({
  useMaterialStock: () => ({
    forCommodity: () => ({ own: [], fleet: [] }),
  }),
  useMaterialStockUpdates: () => undefined,
}));

vi.mock("@/frontend/composables/useVehicleMutations", () => ({
  useVehicleMutations: () => ({
    invalidateHangarQueries: () => Promise.resolve(),
    invalidateVehiclePage: () => Promise.resolve(),
  }),
}));

const comlinkEmit = vi.fn();

vi.mock("@/shared/composables/useComlink", () => ({
  useComlink: () => ({
    emit: (...args: unknown[]) => comlinkEmit(...args),
    on: vi.fn(),
    off: vi.fn(),
  }),
}));

vi.mock("@/shared/composables/useI18n", () => ({
  useI18n: () => ({
    t: (key: string) => key,
    tExists: () => false,
    toNumber: (value: number) => String(value),
  }),
}));

const vehicle = (
  modelModuleIds: string[] = [],
  {
    fitted,
    productionStatus = "flight-ready",
    activeLoadout,
  }: {
    fitted?: Record<string, string>;
    productionStatus?: string;
    activeLoadout?: Record<string, unknown>;
  } = {},
): Vehicle =>
  ({
    id: "v1",
    modelModuleIds,
    modelUpgradeIds: [],
    modelPaintIds: [],
    activeLoadout: fitted
      ? {
          id: "l1",
          name: "Hauler",
          kind: "fleetyards",
          active: true,
          items: Object.entries(fitted).map(([slotPath, itemId]) => ({
            slotPath,
            itemType: "ModelModule",
            itemId,
          })),
        }
      : activeLoadout,
    model: {
      name: "Retaliator",
      slug: "retaliator",
      hasModules: true,
      productionStatus,
      media: {},
      metrics: { cargo: 100 },
    },
  }) as unknown as Vehicle;

const mountClosed = (
  v: Vehicle,
  props: Record<string, unknown> = {},
  attachTo?: Element,
) =>
  mountWithDefaults(Component, {
    props: { vehicle: v, editable: true, ...props },
    attachTo,
  });

type Wrapper = Awaited<ReturnType<typeof mountClosed>>;

// Opens the picker on the first socket, as a click on it does.
const openPicker = async (wrapper: Wrapper) => {
  if (wrapper.find("[data-test='loadout-picker']").exists()) return;

  const socketButton = wrapper.find("[data-loadout-socket][role='button']");
  if (socketButton.exists()) await socketButton.trigger("click");
};

// Open, for the specs about what happens inside the picker.
const mountModal = async (
  v: Vehicle,
  props: Record<string, unknown> = {},
  attachTo?: Element,
) => {
  const wrapper = await mountClosed(v, props, attachTo);
  await openPicker(wrapper);

  return wrapper;
};

// A pick closes the picker, so each one opens it again first.
const pick = async (wrapper: Wrapper, i: number) => {
  await openPicker(wrapper);
  await wrapper
    .findAll("[data-test='loadout-picker-option']")
    [i].trigger("click");
};

const save = async (wrapper: Wrapper) => {
  await wrapper.find("form").trigger("submit");
  await flushPromises();
};

const cargo = (wrapper: Wrapper) => {
  const tile = "[data-test='vehicle-loadout-metric-cargo']";
  const delta = wrapper.find(
    `${tile} [data-test='vehicle-loadout-metric-delta']`,
  );

  return [
    wrapper.get(`${tile} .metrics-card__tile__value`).text(),
    delta.exists() ? delta.text() : undefined,
  ]
    .filter(Boolean)
    .join(" ");
};

beforeEach(() => {
  loadouts.value = [];
  hullSlots.value = [];
  savedSlots.value = [];
  loadoutProblems.value = [];
  gameOnlyProblems.value = [];
  componentOptions.value = [];
  optionsStale.value = false;
  modelHardpoints.value = [];
  hardpointsPending.value = false;
  createVehicleLoadout.mockClear();
  updateVehicleLoadout.mockClear();
  activateVehicleLoadout.mockClear();
  comlinkEmit.mockClear();
});

describe("VehicleLoadoutModal", () => {
  it("shows the ship's cargo with its change against the saved loadout", async () => {
    const wrapper = await mountModal(vehicle(["m1", "m2"]));

    expect(cargo(wrapper)).toBe("100");

    await pick(wrapper, 0);

    expect(cargo(wrapper)).toContain("132");
    expect(cargo(wrapper)).toContain("+32");
  });

  it("lists what the fitting changes from the stock ship beside what changed since saving", async () => {
    const wrapper = await mountModal(
      vehicle(["m1", "m2"], { fitted: { hardpoint_module: "m1" } }),
    );

    expect(wrapper.find("[data-test='vehicle-loadout-changes']").exists()).toBe(
      false,
    );
    expect(
      wrapper
        .get("[data-test='vehicle-loadout-changes-from-stock-cargo']")
        .text(),
    ).toContain("+32");
  });

  it("previews the option under the pointer, then returns to what is picked", async () => {
    const wrapper = await mountModal(
      vehicle(["m1", "m2"], { fitted: { hardpoint_module: "m2" } }),
    );
    const cargoRow = () =>
      wrapper.find("[data-test='vehicle-loadout-comparison-cargo']");

    // The slot's own fitting, before anything is pointed at: no swap to show.
    expect(
      wrapper.get("[data-test='vehicle-loadout-comparison-swap']").text(),
    ).toBe("Combat Module");
    expect(cargoRow().exists()).toBe(false);

    await wrapper
      .findAll("[data-test='loadout-picker-option']")[0]
      .trigger("mouseenter");

    expect(cargoRow().text()).toContain("+32");

    await wrapper
      .get("[data-test='loadout-picker-options']")
      .trigger("mouseleave");

    expect(cargoRow().exists()).toBe(false);
  });

  describe("paint", () => {
    const paintable = () => {
      const ship = vehicle();
      ship.model.hasPaints = true;
      return ship;
    };

    beforeEach(() => {
      paints.value = [
        { id: "p1", name: "Nightbreak", media: {} },
        { id: "p2", name: "Polar", media: {} },
      ];
    });

    afterEach(() => {
      paints.value = [];
      loadouts.value = [];
    });

    it("saves the paint picked for the loadout", async () => {
      const wrapper = await mountClosed(paintable(), {
        newLoadout: true,
        tab: "paint",
      });

      await wrapper
        .get("[data-test='vehicle-loadout-paint-p2'] button")
        .trigger("click");
      await wrapper.get("[data-test='vehicle-loadout-form']").trigger("submit");
      await flushPromises();

      expect(createVehicleLoadout).toHaveBeenCalledWith(
        "v1",
        expect.objectContaining({ modelPaintId: "p2" }),
      );
    });

    it("paints the holo on the paint tab only", async () => {
      const ship = paintable();
      ship.modelPaintIds = ["p1"];
      const wrapper = await mountClosed(ship, {
        newLoadout: true,
        tab: "paint",
      });
      const preview = wrapper.findComponent({ name: "LoadoutPreview" });

      await wrapper
        .get("[data-test='vehicle-loadout-paint-p2'] button")
        .trigger("click");
      expect(preview.props()).toMatchObject({
        painted: true,
        paintId: "p2",
        ownPaintIds: ["p1"],
      });

      wrapper
        .findComponent({ name: "FormTabs" })
        .vm.$emit("update:activeTab", "modules");
      await flushPromises();
      expect(preview.props("painted")).toBe(false);
    });

    it("takes the paint out of a saved loadout again", async () => {
      loadouts.value = [
        {
          id: "l1",
          name: "Night",
          kind: "fleetyards",
          items: [],
          paint: { id: "p1", name: "Nightbreak", slug: "nightbreak" },
        },
      ];
      const wrapper = await mountClosed(paintable(), {
        loadoutId: "l1",
        tab: "paint",
      });

      await wrapper
        .get("[data-test='vehicle-loadout-paint-own'] button")
        .trigger("click");
      await wrapper.get("[data-test='vehicle-loadout-form']").trigger("submit");
      await flushPromises();

      expect(updateVehicleLoadout).toHaveBeenCalledWith(
        "v1",
        "l1",
        expect.objectContaining({ modelPaintId: null }),
      );
    });

    it("starts a copy with the paint of the loadout it is based on", async () => {
      const wrapper = await mountClosed(paintable(), {
        basedOn: {
          id: "s1",
          name: "Expedition",
          system: true,
          items: [],
          paint: { id: "p1", name: "Nightbreak", slug: "nightbreak" },
        },
      });

      await wrapper.get("[data-test='vehicle-loadout-form']").trigger("submit");
      await flushPromises();

      expect(createVehicleLoadout).toHaveBeenCalledWith(
        "v1",
        expect.objectContaining({ modelPaintId: "p1" }),
      );
    });
  });

  it("compares against what is picked, not what was last saved", async () => {
    const wrapper = await mountModal(
      vehicle(["m1", "m2"], { fitted: { hardpoint_module: "m2" } }),
    );

    // Picked, not saved: the combat module gives way to the cargo module.
    await pick(wrapper, 0);
    await openPicker(wrapper);
    await wrapper
      .findAll("[data-test='loadout-picker-option']")[0]
      .trigger("mouseenter");

    expect(
      wrapper.get("[data-test='vehicle-loadout-comparison-swap']").text(),
    ).toBe("Cargo Module");
    expect(
      wrapper.find("[data-test='vehicle-loadout-comparison-cargo']").exists(),
    ).toBe(false);
  });

  it("shows only what a swap changes, and says when it changes nothing", async () => {
    const wrapper = await mountModal(vehicle(["m1", "m2"]));

    // The combat module carries no cargo: the hull's own stays as it is.
    await wrapper
      .findAll("[data-test='loadout-picker-option']")[1]
      .trigger("mouseenter");

    expect(
      wrapper.find("[data-test='vehicle-loadout-comparison-cargo']").exists(),
    ).toBe(false);
    expect(
      wrapper.find("[data-test='vehicle-loadout-comparison-none']").exists(),
    ).toBe(true);
  });

  it("says so when the hull has no slot to fit", async () => {
    const empty = modules.value;
    modules.value = { items: [] };
    const wrapper = await mountModal(vehicle());

    expect(
      wrapper.find("[data-test='vehicle-loadout-no-slots']").exists(),
    ).toBe(true);
    modules.value = empty;
  });

  it("fits one module per slot, swapping rather than adding", async () => {
    const wrapper = await mountModal(vehicle(["m1", "m2"]));

    await pick(wrapper, 0);
    await pick(wrapper, 1);
    await openPicker(wrapper);

    expect(
      wrapper.findAll(
        "[data-test='loadout-picker-option'].loadout-picker__option--selected",
      ),
    ).toHaveLength(1);
  });

  it("saves a new loadout and switches it on when nothing else is", async () => {
    const wrapper = await mountModal(vehicle(["m1"]));

    await pick(wrapper, 0);
    await save(wrapper);

    expect(createVehicleLoadout).toHaveBeenCalledWith("v1", {
      kind: "fleetyards",
      name: "",
      public: false,
      listed: false,
      items: [
        { slotPath: "hardpoint_module", itemType: "ModelModule", itemId: "m1" },
      ],
      modelPaintId: null,
    });
    expect(activateVehicleLoadout).toHaveBeenCalledWith("v1", "new");
  });

  it("finishes the loadout it created when switching it on failed, rather than creating another", async () => {
    activateVehicleLoadout.mockImplementationOnce(() =>
      Promise.reject(new Error("timeout")),
    );
    const wrapper = await mountModal(vehicle(["m1"]));

    await pick(wrapper, 0);
    await save(wrapper);
    await save(wrapper);

    expect(createVehicleLoadout).toHaveBeenCalledTimes(1);
    expect(updateVehicleLoadout).toHaveBeenCalledWith(
      "v1",
      "new",
      expect.objectContaining({ items: [expect.anything()] }),
    );
    expect(activateVehicleLoadout).toHaveBeenCalledTimes(2);
  });

  it("leaves an active linked build switched on when saving a new loadout", async () => {
    const wrapper = await mountModal(
      vehicle(["m1"], { activeLoadout: { id: "link", kind: "link" } }),
    );

    await pick(wrapper, 0);
    await save(wrapper);

    expect(createVehicleLoadout).toHaveBeenCalled();
    expect(activateVehicleLoadout).not.toHaveBeenCalled();
  });

  it("edits the ship's own loadout while a linked build is active", async () => {
    loadouts.value = [
      {
        id: "l3",
        name: "Hauler",
        kind: "fleetyards",
        active: false,
        updatedAt: "2026-10-01T00:00:00Z",
        items: [],
      },
    ];
    const wrapper = await mountModal(
      vehicle(["m1"], { activeLoadout: { id: "link", kind: "link" } }),
    );
    await flushPromises();

    await pick(wrapper, 0);
    await save(wrapper);

    expect(createVehicleLoadout).not.toHaveBeenCalled();
    expect(updateVehicleLoadout).toHaveBeenCalledWith(
      "v1",
      "l3",
      expect.objectContaining({ name: "Hauler" }),
    );
  });

  it("keeps what it does not show yet, inside a slot that stays fitted", async () => {
    loadouts.value = [
      {
        id: "l2",
        name: "Gunship",
        kind: "fleetyards",
        active: false,
        updatedAt: "2026-10-01T00:00:00Z",
        items: [
          {
            slotPath: "hardpoint_module",
            itemType: "ModelModule",
            itemId: "m1",
          },
          {
            slotPath: "hardpoint_module/hardpoint_turret",
            itemType: "Component",
            itemId: "c1",
          },
        ],
      },
    ];
    const wrapper = await mountModal(vehicle(["m1"]), { loadoutId: "l2" });
    await flushPromises();

    await wrapper
      .get("[data-test='vehicle-loadout-name'] input")
      .setValue("Gunship II");
    await save(wrapper);

    expect(updateVehicleLoadout).toHaveBeenCalledWith("v1", "l2", {
      name: "Gunship II",
      items: [
        { slotPath: "hardpoint_module", itemType: "ModelModule", itemId: "m1" },
        {
          slotPath: "hardpoint_module/hardpoint_turret",
          itemType: "Component",
          itemId: "c1",
        },
      ],
      modelPaintId: null,
    });
  });

  it("edits the active fleetyards loadout in place", async () => {
    const wrapper = await mountModal(
      vehicle(["m1", "m2"], { fitted: { hardpoint_module: "m1" } }),
    );

    await pick(wrapper, 1);
    await save(wrapper);

    expect(createVehicleLoadout).not.toHaveBeenCalled();
    expect(updateVehicleLoadout).toHaveBeenCalledWith("v1", "l1", {
      name: "Hauler",
      items: [
        { slotPath: "hardpoint_module", itemType: "ModelModule", itemId: "m2" },
      ],
      modelPaintId: null,
    });
  });

  it("saves an opened loadout only once something changed", async () => {
    loadouts.value = [
      {
        id: "l2",
        name: "Gunship",
        kind: "fleetyards",
        active: false,
        updatedAt: "2026-10-01T00:00:00Z",
        items: [],
      },
    ];
    const wrapper = await mountModal(vehicle(["m1", "m2"]), {
      loadoutId: "l2",
    });
    await flushPromises();

    expect(
      wrapper.get("[data-test='vehicle-loadout-save']").attributes("disabled"),
    ).toBeDefined();
    expect(
      wrapper.find("[data-test='vehicle-loadout-save-as-new']").exists(),
    ).toBe(false);

    await pick(wrapper, 1);

    expect(
      wrapper.get("[data-test='vehicle-loadout-save']").attributes("disabled"),
    ).toBeUndefined();
    expect(
      wrapper.find("[data-test='vehicle-loadout-save-as-new']").exists(),
    ).toBe(true);
  });

  it("saves the fitting as a new loadout beside the one opened", async () => {
    loadouts.value = [
      {
        id: "l2",
        name: "Gunship",
        kind: "fleetyards",
        active: false,
        updatedAt: "2026-10-01T00:00:00Z",
        items: [],
      },
    ];
    const wrapper = await mountModal(vehicle(["m1", "m2"]), {
      loadoutId: "l2",
    });
    await flushPromises();

    await pick(wrapper, 1);
    await wrapper
      .get("[data-test='vehicle-loadout-save-as-new']")
      .trigger("click");
    await flushPromises();

    expect(updateVehicleLoadout).not.toHaveBeenCalled();
    expect(createVehicleLoadout).toHaveBeenCalledWith("v1", {
      kind: "fleetyards",
      name: "",
      items: [
        { slotPath: "hardpoint_module", itemType: "ModelModule", itemId: "m2" },
      ],
      modelPaintId: null,
    });
  });

  it("saves the loadout's visibility as it is switched, apart from the fitting", async () => {
    loadouts.value = [
      {
        id: "l2",
        name: "Medical run",
        public: true,
        kind: "fleetyards",
        active: false,
        updatedAt: "2026-10-01T00:00:00Z",
        items: [],
      },
    ];
    const wrapper = await mountModal(vehicle(["m1"]), { loadoutId: "l2" });
    await flushPromises();

    const toggle = wrapper.get("[data-test='toggle-loadoutPublic']");
    expect((toggle.element as HTMLInputElement).checked).toBe(true);

    // Still saving: the buttons must not take the switch for a change.
    updateVehicleLoadout.mockImplementationOnce(() => new Promise(() => {}));
    (toggle.element as HTMLInputElement).checked = false;
    await toggle.trigger("change");
    await flushPromises();

    expect(updateVehicleLoadout).toHaveBeenCalledWith("v1", "l2", {
      public: false,
    });
    expect(
      wrapper.get("[data-test='vehicle-loadout-save']").attributes("disabled"),
    ).toBeDefined();
    expect(
      wrapper.find("[data-test='vehicle-loadout-save-as-new']").exists(),
    ).toBe(false);
    expect(toggle.attributes("disabled")).toBeDefined();
  });

  it("switches a saved loadout on as the active one at once, and holds the switch on the active one", async () => {
    loadouts.value = [
      {
        id: "l1",
        name: "Hauler",
        public: false,
        kind: "fleetyards",
        active: true,
        updatedAt: "2026-10-01T00:00:00Z",
        items: [],
      },
      {
        id: "l2",
        name: "Medical run",
        public: false,
        kind: "fleetyards",
        active: false,
        updatedAt: "2026-10-01T00:00:00Z",
        items: [],
      },
    ];

    const active = await mountModal(vehicle(["m1"]), { loadoutId: "l1" });
    await flushPromises();
    const on = active.get("[data-test='toggle-loadoutActive']");
    expect((on.element as HTMLInputElement).checked).toBe(true);
    expect(on.attributes("disabled")).toBeDefined();

    const other = await mountModal(vehicle(["m1"]), { loadoutId: "l2" });
    await flushPromises();
    const queryClient = other.getCurrentComponent().appContext.provides
      .VUE_QUERY_CLIENT as QueryClient;
    queryClient.setQueryData(["vehicles", "v1", "loadouts"], loadouts.value);
    const off = other.get("[data-test='toggle-loadoutActive']");
    (off.element as HTMLInputElement).checked = true;
    await off.trigger("change");
    await flushPromises();

    expect(activateVehicleLoadout).toHaveBeenCalledWith("v1", "l2");
    expect(updateVehicleLoadout).not.toHaveBeenCalled();
    expect(
      other.get("[data-test='vehicle-loadout-save']").attributes("disabled"),
    ).toBeDefined();
    // The loadouts tab under the modal shows the switch without a refetch.
    expect(
      (
        queryClient.getQueryData(["vehicles", "v1", "loadouts"]) as {
          id: string;
          active: boolean;
        }[]
      ).map(({ id, active }) => [id, active]),
    ).toEqual([
      ["l1", false],
      ["l2", true],
    ]);
  });

  it("lists a saved loadout at once, apart from its visibility", async () => {
    loadouts.value = [
      {
        id: "l1",
        name: "Medical run",
        public: true,
        listed: false,
        kind: "fleetyards",
        active: false,
        updatedAt: "2026-10-01T00:00:00Z",
        items: [],
      },
    ];
    const wrapper = await mountModal(vehicle(["m1"]), { loadoutId: "l1" });
    await flushPromises();

    const listed = wrapper.get("[data-test='toggle-loadoutListed']");
    expect((listed.element as HTMLInputElement).checked).toBe(false);

    (listed.element as HTMLInputElement).checked = true;
    await listed.trigger("change");
    await flushPromises();

    expect(updateVehicleLoadout).toHaveBeenCalledExactlyOnceWith("v1", "l1", {
      listed: true,
    });
  });

  it("saves a new loadout with the visibility and active state picked for it", async () => {
    const wrapper = await mountModal(
      vehicle(["m1"], { activeLoadout: { id: "l1", kind: "fleetyards" } }),
      { newLoadout: true },
    );
    await flushPromises();

    const isPublic = wrapper.get("[data-test='toggle-loadoutPublic']");
    const isActive = wrapper.get("[data-test='toggle-loadoutActive']");
    expect((isPublic.element as HTMLInputElement).checked).toBe(false);
    expect((isActive.element as HTMLInputElement).checked).toBe(false);

    (isPublic.element as HTMLInputElement).checked = true;
    await isPublic.trigger("change");
    (isActive.element as HTMLInputElement).checked = true;
    await isActive.trigger("change");
    await flushPromises();

    expect(updateVehicleLoadout).not.toHaveBeenCalled();
    expect(activateVehicleLoadout).not.toHaveBeenCalled();

    await save(wrapper);

    expect(createVehicleLoadout).toHaveBeenCalledWith(
      "v1",
      expect.objectContaining({ public: true }),
    );
    expect(activateVehicleLoadout).toHaveBeenCalledWith("v1", "new");
  });

  it("switches a new loadout to a link to a build planned elsewhere, and back", async () => {
    // isVisible reads computed styles, which a detached element does not have.
    const host = document.body.appendChild(document.createElement("div"));
    const wrapper = await mountModal(
      vehicle(["m1"]),
      { newLoadout: true },
      host,
    );
    await flushPromises();

    expect(wrapper.find("[data-test='vehicle-loadout-link']").exists()).toBe(
      false,
    );

    await wrapper.get("[data-test='vehicle-loadout-mode']").trigger("click");

    expect(wrapper.get("[data-test='vehicle-loadout-ship']").isVisible()).toBe(
      false,
    );
    expect(
      wrapper.get("[data-test='vehicle-loadout-save']").attributes("disabled"),
    ).toBeDefined();

    await wrapper
      .get("[data-test='vehicle-loadout-link-url'] input")
      .setValue("https://www.erkul.games/loadout/abc");
    await flushPromises();
    await save(wrapper);

    expect(createVehicleLoadout).toHaveBeenCalledWith("v1", {
      kind: "link",
      name: "",
      url: "https://www.erkul.games/loadout/abc",
      public: false,
    });
    expect(activateVehicleLoadout).toHaveBeenCalledWith("v1", "new");

    wrapper.unmount();
    host.remove();
  });

  it("edits a linked loadout by its name and address", async () => {
    loadouts.value = [
      {
        id: "link",
        name: "Erkul build",
        public: false,
        kind: "link",
        url: "https://www.erkul.games/loadout/abc",
        active: false,
        updatedAt: "2026-10-01T00:00:00Z",
        items: [],
      },
    ];
    const wrapper = await mountModal(vehicle(["m1"]), { loadoutId: "link" });
    await flushPromises();

    expect(wrapper.find("[data-test='vehicle-loadout-mode']").exists()).toBe(
      false,
    );
    const url = wrapper.get("[data-test='vehicle-loadout-link-url'] input");
    expect((url.element as HTMLInputElement).value).toBe(
      "https://www.erkul.games/loadout/abc",
    );

    await url.setValue("https://www.spviewer.eu/performance?loadout=x");
    await flushPromises();
    await save(wrapper);

    expect(updateVehicleLoadout).toHaveBeenCalledWith("v1", "link", {
      name: "Erkul build",
      url: "https://www.spviewer.eu/performance?loadout=x",
    });
    expect(createVehicleLoadout).not.toHaveBeenCalled();
  });

  it("keeps a new loadout's switches through a refresh, private until picked even on a public ship", async () => {
    const ship = {
      ...vehicle(["m1"], { activeLoadout: { id: "l1", kind: "fleetyards" } }),
      public: true,
    } as Vehicle;
    const wrapper = await mountModal(ship, { newLoadout: true });
    await flushPromises();

    const isPublic = () =>
      wrapper.get("[data-test='toggle-loadoutPublic']")
        .element as HTMLInputElement;
    const isActive = wrapper.get("[data-test='toggle-loadoutActive']");
    expect(isPublic().checked).toBe(false);

    (isActive.element as HTMLInputElement).checked = true;
    await isActive.trigger("change");
    await flushPromises();
    expect(isPublic().checked).toBe(false);

    isPublic().checked = true;
    await wrapper.get("[data-test='toggle-loadoutPublic']").trigger("change");
    await flushPromises();

    await wrapper.setProps({ vehicle: { ...ship } });
    await flushPromises();
    expect((isActive.element as HTMLInputElement).checked).toBe(true);
    expect(isPublic().checked).toBe(true);
  });

  it("finishes the link it created when switching it on failed", async () => {
    activateVehicleLoadout.mockImplementationOnce(() =>
      Promise.reject(new Error("timeout")),
    );
    const wrapper = await mountModal(vehicle(["m1"]), { newLoadout: true });
    await flushPromises();

    await wrapper.get("[data-test='vehicle-loadout-mode']").trigger("click");
    const url = wrapper.get("[data-test='vehicle-loadout-link-url'] input");
    await url.setValue("https://www.erkul.games/loadout/abc");
    await flushPromises();
    await save(wrapper);

    expect(wrapper.find("[data-test='vehicle-loadout-mode']").exists()).toBe(
      false,
    );

    await url.setValue("https://www.erkul.games/loadout/fixed");
    await flushPromises();
    await save(wrapper);

    expect(createVehicleLoadout).toHaveBeenCalledTimes(1);
    expect(updateVehicleLoadout).toHaveBeenCalledWith(
      "v1",
      "new",
      expect.objectContaining({ url: "https://www.erkul.games/loadout/fixed" }),
    );
  });

  it("goes back to the fitting from the link", async () => {
    const host = document.body.appendChild(document.createElement("div"));
    const wrapper = await mountModal(
      vehicle(["m1"]),
      { newLoadout: true },
      host,
    );
    await flushPromises();

    const mode = wrapper.get("[data-test='vehicle-loadout-mode']");
    await mode.trigger("click");
    await mode.trigger("click");

    expect(wrapper.find("[data-test='vehicle-loadout-link']").exists()).toBe(
      false,
    );
    expect(wrapper.get("[data-test='vehicle-loadout-ship']").isVisible()).toBe(
      true,
    );

    wrapper.unmount();
    host.remove();
  });

  it("offers a link only for a new loadout", async () => {
    loadouts.value = [
      {
        id: "l2",
        name: "Medical run",
        public: false,
        kind: "fleetyards",
        active: false,
        updatedAt: "2026-10-01T00:00:00Z",
        items: [],
      },
    ];
    const wrapper = await mountModal(vehicle(["m1"]), { loadoutId: "l2" });
    await flushPromises();

    expect(wrapper.find("[data-test='vehicle-loadout-mode']").exists()).toBe(
      false,
    );
  });

  it("does not save the loadout when Enter is pressed in its name", async () => {
    loadouts.value = [
      {
        id: "l2",
        name: "Medical run",
        public: false,
        kind: "fleetyards",
        active: false,
        updatedAt: "2026-10-01T00:00:00Z",
        items: [],
      },
    ];
    const wrapper = await mountModal(vehicle(["m1"]), { loadoutId: "l2" });
    await flushPromises();

    const input = wrapper.get("[data-test='vehicle-loadout-name'] input");
    const enter = new KeyboardEvent("keydown", {
      key: "Enter",
      bubbles: true,
      cancelable: true,
    });
    input.element.dispatchEvent(enter);
    await flushPromises();

    expect(input.element.closest("form")).toBeNull();
    expect(updateVehicleLoadout).not.toHaveBeenCalled();
  });

  it("edits the saved loadout it was opened for, without activating it", async () => {
    loadouts.value = [
      {
        id: "l2",
        name: "Medical run",
        public: false,
        kind: "fleetyards",
        active: false,
        updatedAt: "2026-10-01T00:00:00Z",
        items: [
          {
            slotPath: "hardpoint_module",
            itemType: "ModelModule",
            itemId: "m1",
          },
        ],
      },
    ];
    const wrapper = await mountModal(vehicle(["m1", "m2"]), {
      loadoutId: "l2",
    });
    await flushPromises();

    await pick(wrapper, 1);
    await save(wrapper);

    expect(updateVehicleLoadout).toHaveBeenCalledWith("v1", "l2", {
      name: "Medical run",
      items: [
        { slotPath: "hardpoint_module", itemType: "ModelModule", itemId: "m2" },
      ],
      modelPaintId: null,
    });
    expect(activateVehicleLoadout).not.toHaveBeenCalled();
  });

  it("starts a new loadout beside the active one when asked to", async () => {
    const wrapper = await mountModal(
      vehicle(["m1"], { fitted: { hardpoint_module: "m1" } }),
      { newLoadout: true },
    );

    expect(
      wrapper.findAll(
        "[data-test='loadout-picker-option'].loadout-picker__option--selected",
      ),
    ).toHaveLength(0);

    await save(wrapper);

    expect(createVehicleLoadout).toHaveBeenCalled();
    expect(updateVehicleLoadout).not.toHaveBeenCalled();
  });

  it("does not let a visitor save", async () => {
    const wrapper = await mountModal(vehicle(["m1"]), { editable: false });

    expect(wrapper.find('[data-test="vehicle-loadout-save"]').exists()).toBe(
      false,
    );
    await save(wrapper);

    expect(createVehicleLoadout).not.toHaveBeenCalled();
  });

  it("offers no fitting on a ship that is not flight-ready", async () => {
    const wrapper = await mountModal(
      vehicle(["m1"], { productionStatus: "in-concept" }),
    );

    expect(
      wrapper.find("[data-test='vehicle-loadout-not-flight-ready']").exists(),
    ).toBe(true);
    expect(wrapper.find("[data-test='loadout-picker-options']").exists()).toBe(
      false,
    );
    expect(
      wrapper.get('[data-test="vehicle-loadout-save"]').attributes("disabled"),
    ).toBeDefined();
  });

  it("re-seeds the fitting when the ship it was opened for changes", async () => {
    const wrapper = await mountModal(
      vehicle(["m1", "m2"], { fitted: { hardpoint_module: "m1" } }),
    );

    await wrapper.setProps({
      vehicle: vehicle(["m1", "m2"], { fitted: { hardpoint_module: "m2" } }),
    });
    await flushPromises();

    const selected = wrapper.findAll(
      "[data-test='loadout-picker-option'].loadout-picker__option--selected",
    );
    expect(selected).toHaveLength(1);
    expect(selected[0].text()).toContain("Combat Module");
  });
});

it("keeps owned modules, upgrades and paint out of the loadout", async () => {
  const wrapper = await mountModal(vehicle());
  const ids = wrapper
    .findAllComponents({ name: "FormTab" })
    .map((tab) => tab.props("id"));

  expect(ids).not.toContain("upgrades");
  expect(ids).not.toContain("paints");
  expect(wrapper.find("[data-test='vehicle-addon']").exists()).toBe(false);
});

it("orders systems before propulsion and weapons", async () => {
  const wrapper = await mountModal(vehicle());
  const tabs = wrapper.findAllComponents({ name: "FormTab" });
  expect(tabs.map((tab) => tab.props("id"))).toEqual([
    "radar",
    "coolers",
    "lifeSupport",
    "powerPlants",
    "shields",
    "modules",
    "quantumDrives",
    "flightBlades",
    "missiles",
    "weapons",
    "auxiliary",
    "paint",
  ]);
  for (const [id, category] of [
    ["radar", "radar"],
    ["coolers", "cooler"],
    ["lifeSupport", "lifesupport"],
    ["powerPlants", "powerplant"],
    ["shields", "shieldgenerator"],
    ["modules", "module"],
    ["quantumDrives", "quantumdrive"],
    ["flightBlades", "controller"],
    ["missiles", "missile_racks"],
    ["weapons", "weapons"],
    ["auxiliary", "tractor_beams"],
  ]) {
    const tab = tabs.find((tab) => tab.props("id") === id)!;
    expect(tab.props("icon")).toBe(categoryIcon(category));
  }
});

it("disables the modules category on a ship without modules", async () => {
  const v = vehicle();
  v.model.hasModules = false;
  const wrapper = await mountModal(v);

  expect(
    wrapper
      .findAllComponents({ name: "FormTab" })
      .find((tab) => tab.props("id") === "modules")
      ?.props("disabled"),
  ).toBe(true);
});

it("disables the modules category on a ship that is not flight-ready", async () => {
  const wrapper = await mountModal(
    vehicle(["m1"], { productionStatus: "in-concept" }),
  );

  expect(
    wrapper
      .findAllComponents({ name: "FormTab" })
      .find((tab) => tab.props("id") === "modules")
      ?.props("disabled"),
  ).toBe(true);
});

describe("VehicleLoadoutModal with several sockets", () => {
  const TWO_SLOTS = [
    {
      id: "f1",
      name: "Front Cargo Module",
      slug: "front-cargo",
      slot: "hardpoint_front_module",
      metrics: { cargo: 36 },
    },
    {
      id: "f2",
      name: "Front Torpedo Bay",
      slug: "front-torpedo",
      slot: "hardpoint_front_module",
    },
    {
      id: "r1",
      name: "Rear Cargo Module",
      slug: "rear-cargo",
      slot: "hardpoint_rear_module",
      metrics: { cargo: 38 },
    },
  ] as unknown as ModelModule[];

  let saved: { items: ModelModule[] };

  beforeEach(() => {
    saved = modules.value;
    modules.value = { items: TWO_SLOTS };
  });

  afterEach(() => {
    modules.value = saved;
    vi.unstubAllGlobals();
    delete (HTMLElement.prototype as Partial<HTMLElement>).scrollTo;
  });

  const socket = (wrapper: Wrapper, slot: string) =>
    wrapper.get(`[data-test='loadout-socket-${slot}']`);

  const pickerNames = (wrapper: Wrapper) =>
    wrapper
      .findAll("[data-test='loadout-picker-option'] .loadout-picker__name")
      .map((name) => name.text());

  it("opens with no socket picked and no picker", async () => {
    const wrapper = await mountClosed(vehicle());

    expect(wrapper.find(".loadout-socket--active").exists()).toBe(false);
    expect(wrapper.find("[data-test='loadout-picker']").exists()).toBe(false);
  });

  it("fills the socket it was picked for and closes", async () => {
    const wrapper = await mountClosed(vehicle());

    await socket(wrapper, "hardpoint_front_module").trigger("click");
    expect(pickerNames(wrapper)).toEqual([
      "Front Cargo Module",
      "Front Torpedo Bay",
    ]);

    await wrapper
      .findAll("[data-test='loadout-picker-option']")[1]
      .trigger("click");

    expect(wrapper.find("[data-test='loadout-picker']").exists()).toBe(false);
    expect(wrapper.find(".loadout-socket--active").exists()).toBe(false);
    expect(
      socket(wrapper, "hardpoint_front_module")
        .get("[data-test='loadout-socket-name']")
        .text(),
    ).toBe("Front Torpedo Bay");
  });

  it("empties a socket from the picker", async () => {
    const wrapper = await mountClosed(
      vehicle([], {
        fitted: {
          hardpoint_front_module: "f1",
          hardpoint_rear_module: "r1",
        },
      }),
    );

    await socket(wrapper, "hardpoint_rear_module").trigger("click");
    await wrapper.get("[data-test='loadout-picker-empty']").trigger("click");

    expect(socket(wrapper, "hardpoint_rear_module").classes()).toContain(
      "loadout-socket--empty",
    );
    expect(wrapper.find("[data-test='loadout-picker']").exists()).toBe(false);
  });

  it("closes from the active socket, its close button and a press outside", async () => {
    const host = document.createElement("div");
    document.body.appendChild(host);
    const wrapper = await mountWithDefaults(Component, {
      props: { vehicle: vehicle(), editable: true },
      attachTo: host,
    });
    const picker = () => wrapper.find("[data-test='loadout-picker']");

    await socket(wrapper, "hardpoint_front_module").trigger("click");
    expect(picker().exists()).toBe(true);
    await socket(wrapper, "hardpoint_front_module").trigger("click");
    expect(picker().exists()).toBe(false);

    await socket(wrapper, "hardpoint_rear_module").trigger("click");
    await wrapper.get("[data-test='loadout-picker-close']").trigger("click");
    expect(picker().exists()).toBe(false);

    await socket(wrapper, "hardpoint_rear_module").trigger("click");
    document.body.dispatchEvent(new Event("pointerdown", { bubbles: true }));
    await nextTick();
    expect(picker().exists()).toBe(false);

    wrapper.unmount();
    host.remove();
  });

  it("switches sockets without closing on the way", async () => {
    const wrapper = await mountClosed(vehicle());

    await socket(wrapper, "hardpoint_front_module").trigger("click");
    socket(wrapper, "hardpoint_rear_module").element.dispatchEvent(
      new Event("pointerdown", { bubbles: true }),
    );
    await socket(wrapper, "hardpoint_rear_module").trigger("click");

    expect(
      socket(wrapper, "hardpoint_rear_module").attributes("aria-pressed"),
    ).toBe("true");
    expect(pickerNames(wrapper)).toEqual(["Rear Cargo Module"]);
  });

  it("opens the picker under the active socket on a phone", async () => {
    const wrapper = await mountModal(vehicle());

    expect(
      wrapper
        .get("[data-test='loadout-socket-board-active']")
        .find("[data-test='loadout-picker']")
        .exists(),
    ).toBe(true);
  });

  it("puts the picker beside the sockets where there is room", async () => {
    vi.stubGlobal(
      "matchMedia",
      vi.fn(() => ({ matches: false })),
    );
    // At desktop width the tab strip scrolls its active tab into view, which
    // jsdom has no implementation of.
    HTMLElement.prototype.scrollTo = vi.fn();
    const wrapper = await mountModal(vehicle());

    expect(
      wrapper.find("[data-test='loadout-socket-board-active']").exists(),
    ).toBe(false);
    expect(
      wrapper
        .find(".vehicle-loadout__picker[data-test='loadout-picker']")
        .exists(),
    ).toBe(true);
  });

  it("says nothing is fitted to a visitor rather than showing a blank tab", async () => {
    const wrapper = await mountClosed(vehicle(), { editable: false });

    expect(
      wrapper.find("[data-test='vehicle-loadout-nothing-fitted']").exists(),
    ).toBe(true);
  });

  it("hands focus into the picker and back to its socket", async () => {
    const host = document.createElement("div");
    document.body.appendChild(host);
    const wrapper = await mountWithDefaults(Component, {
      props: { vehicle: vehicle(), editable: true },
      attachTo: host,
    });

    await socket(wrapper, "hardpoint_front_module").trigger("click");
    await flushPromises();
    expect(
      wrapper
        .get("[data-test='loadout-picker']")
        .element.contains(document.activeElement),
    ).toBe(true);

    await wrapper.get("[data-test='loadout-picker-close']").trigger("click");
    await flushPromises();
    expect(document.activeElement?.getAttribute("data-test")).toBe(
      "loadout-socket-hardpoint_front_module",
    );

    wrapper.unmount();
    host.remove();
  });

  it("shows a visitor only the filled sockets, and no picker", async () => {
    const wrapper = await mountModal(
      vehicle([], { fitted: { hardpoint_rear_module: "r1" } }),
      { editable: false },
    );

    expect(wrapper.findAll(".loadout-socket")).toHaveLength(1);
    expect(socket(wrapper, "hardpoint_rear_module").element.tagName).toBe(
      "DIV",
    );
    expect(wrapper.find("[data-test='loadout-picker']").exists()).toBe(false);
  });
});

describe("VehicleLoadoutModal component tabs", () => {
  const STOCK_GIMBAL = { id: "g1", name: "Stock Gimbal", size: "3" };
  const STOCK_GUN = { id: "gun1", name: "Stock Gun", size: "3" };
  const OTHER_GUN = { id: "gun2", name: "Other Gun", size: "2" };
  const OTHER_GIMBAL = { id: "g2", name: "Other Gimbal", size: "3" };

  const gunPort = (name: string, stock?: unknown) => ({
    name,
    hardpointId: `port-${name}`,
    category: "weapons",
    minSize: 2,
    maxSize: 3,
    types: ["WeaponGun"],
    editable: true,
    stock,
    slots: [],
  });

  beforeEach(() => {
    hullSlots.value = [
      {
        name: "hardpoint_gun_nose",
        hardpointId: "hull-nose",
        category: "weapon_mounts",
        minSize: 3,
        maxSize: 3,
        types: ["Turret"],
        editable: true,
        stock: STOCK_GIMBAL,
        slots: [gunPort("hardpoint_class_2", STOCK_GUN)],
      },
    ];
  });

  const socket = (wrapper: Wrapper, path: string) =>
    wrapper.get(`[data-test='loadout-socket-${path}']`);

  const choose = async (wrapper: Wrapper, path: string, name: string) => {
    await socket(wrapper, path).trigger("click");
    await flushPromises();

    const option = wrapper
      .findAll("[data-test='loadout-picker-option']")
      .find((entry) => entry.text().includes(name));
    await option!.trigger("click");
    await flushPromises();
  };

  const savedItems = () =>
    (updateVehicleLoadout.mock.calls.at(-1)?.[2] as { items: unknown[] })
      ?.items ??
    (createVehicleLoadout.mock.calls.at(-1)?.[1] as { items: unknown[] })
      ?.items;

  it("lists a mount and the gun inside it with their stock parts", async () => {
    const wrapper = await mountClosed(vehicle(), { tab: "weapons" });
    await flushPromises();

    expect(socket(wrapper, "hardpoint_gun_nose").text()).toContain(
      "Stock Gimbal",
    );
    expect(
      socket(wrapper, "hardpoint_gun_nose/hardpoint_class_2").text(),
    ).toContain("Stock Gun");
  });

  it("saves a gun fitted into the stock mount by its slot path", async () => {
    componentOptions.value = [
      { component: STOCK_GUN, slots: [] },
      { component: OTHER_GUN, slots: [] },
    ];
    const wrapper = await mountClosed(vehicle(), { tab: "weapons" });
    await flushPromises();

    await choose(wrapper, "hardpoint_gun_nose/hardpoint_class_2", "Other Gun");
    await save(wrapper);

    expect(savedItems()).toEqual([
      {
        slotPath: "hardpoint_gun_nose/hardpoint_class_2",
        itemType: "Component",
        itemId: "gun2",
      },
    ]);
  });

  describe("crafting", () => {
    const CRAFTABLE_GUN = { ...STOCK_GUN, craftable: true };

    beforeEach(() => {
      recipes.value = { items: [{ id: "bp", slug: "bp-gun" }] };
      componentOptions.value = [
        { component: CRAFTABLE_GUN, slots: [] },
        { component: OTHER_GUN, slots: [] },
      ];
      hullSlots.value = [
        {
          name: "hardpoint_gun_nose",
          hardpointId: "hull-nose",
          category: "weapon_mounts",
          minSize: 3,
          maxSize: 3,
          types: ["Turret"],
          editable: true,
          stock: STOCK_GIMBAL,
          slots: [gunPort("hardpoint_class_2", CRAFTABLE_GUN)],
        },
      ];
    });

    afterEach(() => {
      recipes.value = { items: [] };
    });

    const GUN = "hardpoint_gun_nose/hardpoint_class_2";

    const craft = async (wrapper: Wrapper) => {
      await wrapper
        .get(`[data-test='loadout-socket-craft-${GUN}']`)
        .trigger("click");
      await flushPromises();
    };

    // Every recipe slot of the draft at one grade, through each slot's input.
    const setQualities = async (wrapper: Wrapper, quality: number) => {
      for (const input of wrapper.findAll(
        "[data-test='blueprint-crafter-slots'] input[type='number']",
      )) {
        await input.setValue(String(quality));
      }
      await flushPromises();
    };

    const press = async (wrapper: Wrapper, testId: string) => {
      await wrapper.get(`[data-test='${testId}']`).trigger("click");
      await flushPromises();
    };

    describe("with parts the reader owns", () => {
      const lot = (quality?: number, attributes = {}) => ({
        componentId: "gun1",
        quantity: 2,
        inventory: { name: "Workshop", slug: "workshop" },
        ...(quality && {
          crafted: {
            blueprintId: "bp",
            blueprintSlug: "bp-gun",
            qualities: [{ position: 0, quality }],
          },
        }),
        ...attributes,
      });

      afterEach(() => {
        ownedComponents.value = [];
      });

      const openGun = async () => {
        const wrapper = await mountClosed(vehicle(), { tab: "weapons" });
        await flushPromises();
        await socket(wrapper, GUN).trigger("click");
        await flushPromises();

        return wrapper;
      };

      const rows = (wrapper: Wrapper) =>
        wrapper.findAll("[data-test='loadout-picker-option']");

      const row = (wrapper: Wrapper, text: string) =>
        rows(wrapper).find((entry) => entry.text().includes(text))!;

      it("offers each crafted grade once, ahead of the catalogue, with where it is", async () => {
        ownedComponents.value = [
          lot(750),
          lot(750, { quantity: 1, inventory: undefined }),
          lot(900),
        ];
        const wrapper = await openGun();

        expect(rows(wrapper)).toHaveLength(4);
        const places = rows(wrapper).map((entry) =>
          entry.find("[data-test='loadout-picker-places']").exists(),
        );
        expect(places).toEqual([true, true, false, false]);
        expect(
          rows(wrapper)
            .map((entry) => entry.text())
            .filter((text) =>
              text.includes(
                "Workshop × 2 · labels.loadoutPicker.rsiHangar × 1",
              ),
            ),
        ).toHaveLength(1);
      });

      it("fits a crafted batch crafted, and saves its recipe and grades", async () => {
        ownedComponents.value = [lot(750)];
        const wrapper = await openGun();

        await row(wrapper, "Workshop").trigger("click");
        await flushPromises();

        expect(socket(wrapper, GUN).text()).toContain(
          "labels.vehicleLoadout.crafted",
        );

        await save(wrapper);
        expect(savedItems()).toEqual([
          {
            slotPath: GUN,
            itemType: "Component",
            itemId: "gun1",
            crafted: {
              blueprintId: "bp",
              qualities: [{ position: 0, quality: 750 }],
            },
          },
        ]);
      });

      it("shows the batch a slot holds as picked, and takes its crafting off with the plain part", async () => {
        ownedComponents.value = [lot(750)];
        const wrapper = await openGun();
        await row(wrapper, "Workshop").trigger("click");
        await flushPromises();
        await socket(wrapper, GUN).trigger("click");
        await flushPromises();

        expect(
          rows(wrapper).map((entry) => entry.attributes("aria-pressed")),
        ).toEqual(["true", "false", "false"]);

        await row(wrapper, "labels.loadoutPicker.stock").trigger("click");
        await flushPromises();
        expect(socket(wrapper, GUN).text()).not.toContain(
          "labels.vehicleLoadout.crafted",
        );
      });

      it("asks for them only where somebody is signed in", async () => {
        await openGun();
        expect(ownedEnabled?.()).toBe(true);

        signedIn.value = false;
        expect(ownedEnabled?.()).toBe(false);
        signedIn.value = true;
      });
    });

    it("offers crafting on a socket only for a part a recipe makes", async () => {
      const wrapper = await mountClosed(vehicle(), { tab: "weapons" });
      await flushPromises();

      expect(
        wrapper.find(`[data-test='loadout-socket-craft-${GUN}']`).exists(),
      ).toBe(true);
      expect(
        wrapper
          .find("[data-test='loadout-socket-craft-hardpoint_gun_nose']")
          .exists(),
      ).toBe(false);
    });

    it("opens the crafter in the picker's place, and the socket's own press goes back to picking", async () => {
      const wrapper = await mountClosed(vehicle(), { tab: "weapons" });
      await flushPromises();

      await craft(wrapper);
      expect(wrapper.find("[data-test='blueprint-crafter']").exists()).toBe(
        true,
      );
      expect(wrapper.find("[data-test='loadout-picker']").exists()).toBe(false);

      await socket(wrapper, GUN).trigger("click");
      await flushPromises();
      expect(wrapper.find("[data-test='blueprint-crafter']").exists()).toBe(
        false,
      );
      expect(wrapper.find("[data-test='loadout-picker']").exists()).toBe(true);
    });

    it("saves the stock part as crafted, with a quality per recipe slot", async () => {
      const wrapper = await mountClosed(vehicle(), { tab: "weapons" });
      await flushPromises();

      await craft(wrapper);
      await setQualities(wrapper, 750);

      // Nothing reaches the loadout before Apply.
      expect(socket(wrapper, GUN).text()).not.toContain(
        "labels.vehicleLoadout.crafted",
      );

      await press(wrapper, "blueprint-crafter-apply");

      expect(wrapper.find("[data-test='blueprint-crafter']").exists()).toBe(
        false,
      );
      expect(socket(wrapper, GUN).text()).toContain(
        "labels.vehicleLoadout.crafted",
      );

      await save(wrapper);

      expect(savedItems()).toEqual([
        {
          slotPath: GUN,
          itemType: "Component",
          itemId: "gun1",
          crafted: {
            blueprintId: "bp",
            // The second slot moves no stat, so it carries no grade.
            qualities: [{ position: 0, quality: 750 }],
          },
        },
      ]);
    });

    it("crafts a part that has two recipes from the one picked", async () => {
      recipes.value = {
        items: [
          { id: "bp", slug: "bp-gun" },
          { id: "bp2", slug: "bp-gun-2" },
        ],
      };
      const wrapper = await mountClosed(vehicle(), { tab: "weapons" });
      await flushPromises();

      await craft(wrapper);
      await press(wrapper, "blueprint-crafter-recipe-bp2");
      await press(wrapper, "blueprint-crafter-apply");
      await save(wrapper);

      expect(savedItems()).toEqual([
        {
          slotPath: GUN,
          itemType: "Component",
          itemId: "gun1",
          crafted: {
            blueprintId: "bp2",
            qualities: [{ position: 0, quality: 500 }],
          },
        },
      ]);
    });

    it("opens a part not crafted yet as crafted, and Discard leaves the loadout as it was", async () => {
      const wrapper = await mountClosed(vehicle(), { tab: "weapons" });
      await flushPromises();

      await craft(wrapper);
      expect(
        wrapper.findAll(
          "[data-test='blueprint-crafter-slots'] .blueprint-slot",
        ),
      ).toHaveLength(2);
      // The slots' ramps are the blueprint page's; the crafter lists the
      // figures under the slots instead.
      const slots = wrapper.get("[data-test='blueprint-crafter-slots']");
      expect(slots.find(".blueprint-slot__stats").exists()).toBe(false);
      expect(slots.find(".blueprint-slot__no-stats").exists()).toBe(false);
      expect(slots.get("[data-test='blueprint-slot-moves']").text()).toBe(
        "Integrity, Coolant Rating",
      );
      expect(
        wrapper.find("[data-test='blueprint-crafter-remove']").exists(),
      ).toBe(false);

      await setQualities(wrapper, 1000);
      await press(wrapper, "blueprint-crafter-discard");
      await save(wrapper);

      expect(savedItems()).toEqual([]);
    });

    it("lists every stat the recipe moves, those the loadout does not measure included", async () => {
      const wrapper = await mountClosed(vehicle(), { tab: "weapons" });
      await flushPromises();

      await craft(wrapper);
      await setQualities(wrapper, 1000);

      const stats = wrapper.get("[data-test='blueprint-crafter-stats']");
      expect(
        stats
          .get("[data-test='blueprint-crafter-stat-gpp_health_maxhealth']")
          .text(),
      ).toContain("+10.0%");
      expect(
        stats
          .get(
            "[data-test='blueprint-crafter-stat-gpp_itemresource_coolantgeneration']",
          )
          .text(),
      ).toContain("+20.0%");
    });

    it("stays open on a press elsewhere, and holds the save until applied or discarded", async () => {
      const wrapper = await mountClosed(vehicle(), { tab: "weapons" });
      await flushPromises();

      await craft(wrapper);
      document.body.dispatchEvent(new PointerEvent("pointerdown"));
      await flushPromises();

      expect(wrapper.find("[data-test='blueprint-crafter']").exists()).toBe(
        true,
      );

      await save(wrapper);
      expect(savedItems()).toBeUndefined();

      await press(wrapper, "blueprint-crafter-apply");
      await save(wrapper);
      expect(savedItems()).toHaveLength(1);
    });

    it("reopens a crafted part on its crafting, which Remove takes back", async () => {
      const wrapper = await mountClosed(vehicle(), { tab: "weapons" });
      await flushPromises();

      await craft(wrapper);
      await setQualities(wrapper, 250);
      await press(wrapper, "blueprint-crafter-apply");

      await craft(wrapper);
      expect(
        wrapper.get(
          "[data-test='blueprint-crafter-slots'] input[type='number']",
        ).element,
      ).toHaveProperty("value", "250");

      await press(wrapper, "blueprint-crafter-remove");
      expect(socket(wrapper, GUN).text()).not.toContain(
        "labels.vehicleLoadout.crafted",
      );

      await save(wrapper);
      expect(savedItems()).toEqual([]);
    });

    it("drops the crafting when another part is picked for the slot", async () => {
      const wrapper = await mountClosed(vehicle(), { tab: "weapons" });
      await flushPromises();

      await craft(wrapper);
      await press(wrapper, "blueprint-crafter-apply");
      await choose(wrapper, GUN, "Other Gun");
      await save(wrapper);

      expect(savedItems()).toEqual([
        { slotPath: GUN, itemType: "Component", itemId: "gun2" },
      ]);
    });
  });

  it("a swapped mount brings its own empty ports and drops the old gun", async () => {
    componentOptions.value = [
      { component: OTHER_GUN, slots: [] },
      { component: OTHER_GIMBAL, slots: [gunPort("hardpoint_gun")] },
    ];
    const wrapper = await mountClosed(vehicle(), { tab: "weapons" });
    await flushPromises();

    await choose(wrapper, "hardpoint_gun_nose/hardpoint_class_2", "Other Gun");
    await choose(wrapper, "hardpoint_gun_nose", "Other Gimbal");

    expect(
      wrapper
        .find(
          "[data-test='loadout-socket-hardpoint_gun_nose/hardpoint_class_2']",
        )
        .exists(),
    ).toBe(false);
    expect(
      socket(wrapper, "hardpoint_gun_nose/hardpoint_gun").text(),
    ).toContain("labels.loadoutPicker.emptySocket");

    await save(wrapper);

    expect(savedItems()).toEqual([
      { slotPath: "hardpoint_gun_nose", itemType: "Component", itemId: "g2" },
    ]);
  });

  it("asks for a slot's options with the ports above it", async () => {
    const wrapper = await mountClosed(vehicle(), { tab: "weapons" });
    await flushPromises();

    await socket(wrapper, "hardpoint_gun_nose/hardpoint_class_2").trigger(
      "click",
    );
    await flushPromises();

    expect(optionsParams().ancestorIds).toEqual(["hull-nose"]);
  });

  describe("based on a loadout the game ships", () => {
    const gun = "hardpoint_gun_nose/hardpoint_class_2";

    const special = {
      id: "s1",
      name: "Wikelo War Special",
      kind: "fleetyards",
      system: true,
      active: true,
      public: true,
      items: [
        { slotPath: gun, itemType: "Component", itemId: "gun2" },
        { slotPath: "hardpoint_locked", itemType: "Component", itemId: "x1" },
      ],
    };

    it("saves a copy of the reader's own, without what only the game fits", async () => {
      gameOnlyProblems.value = [
        {
          slotPath: "hardpoint_locked",
          itemType: "Component",
          itemId: "x1",
          itemName: "Locked Part",
          code: "slot_not_editable",
        },
      ];
      const wrapper = await mountClosed(vehicle(), {
        tab: "weapons",
        basedOn: special,
      });
      await flushPromises();

      expect(
        wrapper.get("[data-test='vehicle-loadout-game-only']").text(),
      ).toContain("Locked Part");

      await save(wrapper);

      expect(updateVehicleLoadout).not.toHaveBeenCalled();
      expect(createVehicleLoadout).toHaveBeenCalledWith(
        "v1",
        expect.objectContaining({ name: "Wikelo War Special", public: false }),
      );
      expect(savedItems()).toEqual([
        expect.objectContaining({ slotPath: gun, itemId: "gun2" }),
      ]);
    });

    it("saves a copy of one another player listed, unlisted and with their power presets", async () => {
      const powerPresets = [{ name: "Stealth", scm: [], nav: [] }];
      const wrapper = await mountClosed(vehicle(), {
        tab: "weapons",
        basedOn: {
          ...special,
          id: "p1",
          name: "Bounty fit",
          system: false,
          listed: true,
          powerPresets,
          items: [
            { slotPath: gun, itemType: "Component", itemId: "gun2" },
            { slotPath: "hardpoint_gone", itemType: "Component", itemId: "x" },
          ],
          owner: { username: "ada", publicHangar: false },
        },
      });
      await flushPromises();

      expect(wrapper.get("[data-test='loadout-owner']").text()).toContain(
        "ada",
      );

      await save(wrapper);

      expect(createVehicleLoadout).toHaveBeenCalledWith(
        "v1",
        expect.objectContaining({
          name: "Bounty fit",
          public: false,
          listed: false,
          powerPresets,
        }),
      );
      expect(savedItems()).toEqual([
        expect.objectContaining({ slotPath: gun, itemId: "gun2" }),
      ]);
    });

    it("leaves them out too when they are known only after opening", async () => {
      const wrapper = await mountClosed(vehicle(), {
        tab: "weapons",
        basedOn: special,
      });
      await flushPromises();

      gameOnlyProblems.value = [
        {
          slotPath: gun,
          itemType: "Component",
          itemId: "gun2",
          itemName: "Locked Part",
          code: "slot_not_editable",
        },
      ];
      await flushPromises();
      await save(wrapper);

      expect(savedItems()).not.toContainEqual(
        expect.objectContaining({ itemId: "gun2" }),
      );
    });

    it("never opens the one the ship flies for editing", async () => {
      const wrapper = await mountClosed(
        vehicle([], { activeLoadout: special }),
        { tab: "weapons" },
      );
      await flushPromises();
      await save(wrapper);

      expect(updateVehicleLoadout).not.toHaveBeenCalled();
      expect(createVehicleLoadout).toHaveBeenCalled();
    });
  });

  describe("with items a new build refuses", () => {
    const gun = "hardpoint_gun_nose/hardpoint_class_2";

    beforeEach(() => {
      loadouts.value = [
        {
          id: "l2",
          name: "Gunship",
          kind: "fleetyards",
          active: false,
          updatedAt: "2026-10-01T00:00:00Z",
          items: [
            { slotPath: gun, itemType: "Component", itemId: "gun2" },
            { slotPath: "hardpoint_gone", itemType: "Component", itemId: "x1" },
          ],
        },
      ];
      loadoutProblems.value = [
        {
          slotPath: gun,
          itemType: "Component",
          itemId: "gun2",
          itemName: "Other Gun",
          code: "component_not_in_slot",
        },
        {
          slotPath: "hardpoint_gone",
          itemType: "Component",
          itemId: "x1",
          itemName: "Gone Gun",
          code: "slot_unknown",
        },
      ];
      componentOptions.value = [
        { component: STOCK_GUN, slots: [] },
        { component: OTHER_GUN, slots: [] },
        { component: { id: "gun3", name: "Third Gun", size: "3" }, slots: [] },
      ];
    });

    it("marks them, lists them, and a save takes them out", async () => {
      const wrapper = await mountClosed(vehicle(), {
        tab: "weapons",
        loadoutId: "l2",
      });
      await flushPromises();

      expect(socket(wrapper, gun).classes()).toContain(
        "loadout-socket--refused",
      );
      const notice = wrapper.get("[data-test='vehicle-loadout-refused']");
      expect(notice.text()).toContain("Other Gun");
      expect(notice.text()).toContain("Gone Gun");
      expect(
        wrapper
          .get("[data-test='vehicle-loadout-save']")
          .attributes("disabled"),
      ).toBeUndefined();

      await save(wrapper);

      expect(savedItems()).toEqual([]);
    });

    it("settles one once its slot holds something else", async () => {
      const wrapper = await mountClosed(vehicle(), {
        tab: "weapons",
        loadoutId: "l2",
      });
      await flushPromises();

      await choose(wrapper, gun, "Third Gun");

      expect(socket(wrapper, gun).classes()).not.toContain(
        "loadout-socket--refused",
      );
      const notice = wrapper.get("[data-test='vehicle-loadout-refused']");
      expect(notice.text()).not.toContain("Other Gun");
      expect(notice.text()).toContain("Gone Gun");

      await save(wrapper);

      expect(savedItems()).toEqual([
        { slotPath: gun, itemType: "Component", itemId: "gun3" },
      ]);
    });
  });

  it("marks a slot that differs from the saved loadout as changed", async () => {
    componentOptions.value = [
      { component: STOCK_GUN, slots: [] },
      { component: OTHER_GUN, slots: [] },
    ];
    const wrapper = await mountClosed(vehicle(), { tab: "weapons" });
    await flushPromises();

    const gun = "hardpoint_gun_nose/hardpoint_class_2";
    expect(socket(wrapper, gun).classes()).toContain(
      "loadout-socket--occupied",
    );
    expect(socket(wrapper, gun).classes()).not.toContain(
      "loadout-socket--changed",
    );

    await choose(wrapper, gun, "Other Gun");

    expect(socket(wrapper, gun).classes()).toContain("loadout-socket--changed");
  });

  it("empties a slot that came with a part, and what sat inside it goes", async () => {
    componentOptions.value = [{ component: STOCK_GIMBAL, slots: [] }];
    const wrapper = await mountClosed(vehicle(), { tab: "weapons" });
    await flushPromises();

    await socket(wrapper, "hardpoint_gun_nose").trigger("click");
    await flushPromises();
    await wrapper.get("[data-test='loadout-picker-empty']").trigger("click");
    await flushPromises();

    expect(socket(wrapper, "hardpoint_gun_nose").text()).toContain(
      "labels.loadoutPicker.emptySocket",
    );
    expect(
      wrapper
        .find(
          "[data-test='loadout-socket-hardpoint_gun_nose/hardpoint_class_2']",
        )
        .exists(),
    ).toBe(false);

    await save(wrapper);

    expect(savedItems()).toEqual([
      { slotPath: "hardpoint_gun_nose", itemType: "Empty" },
    ]);
  });

  it("re-picking the part a slot holds keeps what was fitted inside it", async () => {
    componentOptions.value = [
      { component: STOCK_GIMBAL, slots: [] },
      { component: OTHER_GUN, slots: [] },
    ];
    const wrapper = await mountClosed(vehicle(), { tab: "weapons" });
    await flushPromises();

    await choose(wrapper, "hardpoint_gun_nose/hardpoint_class_2", "Other Gun");
    await choose(wrapper, "hardpoint_gun_nose", "Stock Gimbal");
    await save(wrapper);

    expect(savedItems()).toEqual([
      {
        slotPath: "hardpoint_gun_nose/hardpoint_class_2",
        itemType: "Component",
        itemId: "gun2",
      },
    ]);
  });

  it("never stacks empty slots of one size that take different parts", async () => {
    hullSlots.value = [
      {
        ...gunPort("hardpoint_gun_wing"),
        category: "weapons",
        types: ["WeaponGun"],
      },
      {
        ...gunPort("hardpoint_turret_wing"),
        category: "weapon_mounts",
        types: ["Turret"],
      },
    ];
    const wrapper = await mountClosed(vehicle(), { tab: "weapons" });
    await flushPromises();

    expect(socket(wrapper, "hardpoint_gun_wing").text()).toContain(
      "labels.loadoutPicker.emptySocket",
    );
    expect(socket(wrapper, "hardpoint_turret_wing").text()).toContain(
      "labels.loadoutPicker.emptySocket",
    );
  });

  it("picking the stock part again clears the slot", async () => {
    componentOptions.value = [
      { component: STOCK_GUN, slots: [] },
      { component: OTHER_GUN, slots: [] },
    ];
    const wrapper = await mountClosed(vehicle(), { tab: "weapons" });
    await flushPromises();

    await choose(wrapper, "hardpoint_gun_nose/hardpoint_class_2", "Other Gun");
    await choose(wrapper, "hardpoint_gun_nose/hardpoint_class_2", "Stock Gun");
    await save(wrapper);

    expect(savedItems()).toEqual([]);
  });

  it("lists a slot's parts best first by the figure that ranks them", async () => {
    const shield = (id: string, name: string, maxHealth: number) => ({
      id,
      name,
      size: "1",
      category: "shieldgenerator",
      type: "Shield",
      typeData: { maxHealth, maxRegen: 100 },
    });
    hullSlots.value = [
      {
        name: "hardpoint_shield_generator",
        hardpointId: "hull-shield",
        category: "shieldgenerator",
        minSize: 1,
        maxSize: 1,
        types: ["Shield"],
        editable: true,
        swappable: true,
        stock: shield("s1", "Weak Shield", 1000),
        slots: [],
      },
    ];
    componentOptions.value = [
      { component: shield("s1", "Weak Shield", 1000), slots: [] },
      { component: shield("s2", "Strong Shield", 3000), slots: [] },
    ];
    const wrapper = await mountClosed(vehicle(), { tab: "shields" });
    await flushPromises();

    await socket(wrapper, "hardpoint_shield_generator").trigger("click");
    await flushPromises();

    const names = wrapper
      .findAll("[data-test='loadout-picker-option'] .loadout-picker__name")
      .map((name) => name.text());
    expect(names).toEqual(["Strong Shield", "Weak Shield"]);
    expect(wrapper.get("[data-test='loadout-picker-option']").text()).toContain(
      "+200%",
    );
  });

  it("leads the ship's figures with the open tab's card, cut down", async () => {
    modelHardpoints.value = [
      {
        id: "hp-power",
        name: "hardpoint_power_plant",
        category: "powerplant",
        component: {
          id: "pp",
          name: "Plant",
          size: "1",
          type: "PowerPlant",
          typeData: { powerBase: 12 },
        },
        hardpoints: [],
      },
    ];
    const weapons = await mountClosed(vehicle(), { tab: "weapons" });
    await flushPromises();

    expect(
      weapons.find("[data-test='vehicle-loadout-metric-dps']").exists(),
    ).toBe(true);

    const modules = await mountClosed(vehicle(["m1"]), { tab: "modules" });
    await flushPromises();

    expect(
      modules.find("[data-test='vehicle-loadout-metric-dps']").exists(),
    ).toBe(false);
    expect(
      modules.find("[data-test='vehicle-loadout-metric-cargo']").exists(),
    ).toBe(true);
  });

  it("holds the open tab's card with placeholders until the hardpoints are in", async () => {
    hardpointsPending.value = true;
    const wrapper = await mountClosed(vehicle(), { tab: "weapons" });
    await flushPromises();

    expect(
      wrapper.find("[data-test='vehicle-loadout-metrics-loading']").exists(),
    ).toBe(true);
    expect(
      wrapper.find("[data-test='vehicle-loadout-metric-dps']").exists(),
    ).toBe(false);

    modelHardpoints.value = [
      {
        id: "hp-power",
        name: "hardpoint_power_plant",
        category: "powerplant",
        component: {
          id: "pp",
          name: "Plant",
          size: "1",
          type: "PowerPlant",
          typeData: { powerBase: 12 },
        },
        hardpoints: [],
      },
    ];
    hardpointsPending.value = false;
    await flushPromises();

    expect(
      wrapper.find("[data-test='vehicle-loadout-metrics-loading']").exists(),
    ).toBe(false);
    expect(
      wrapper.find("[data-test='vehicle-loadout-metric-dps']").exists(),
    ).toBe(true);
  });

  it("lists the slots a fitted module brings in their category's tab", async () => {
    const saved = modules.value;
    modules.value = {
      items: [
        {
          id: "m1",
          name: "Combat Module",
          slug: "combat",
          slot: "hardpoint_module",
          hardpoints: [
            {
              id: "module-shield",
              name: "hardpoint_shield_generator_module",
              category: "shieldgenerator",
              minSize: 1,
              maxSize: 1,
              types: ["Shield"],
              component: { id: "ms", name: "Module Shield", size: "1" },
              hardpoints: [],
            },
          ],
        },
      ] as unknown as ModelModule[],
    };
    hullSlots.value = [
      {
        name: "hardpoint_module",
        hardpointId: "hull-module",
        category: "module",
        types: ["Module"],
        editable: true,
        slots: [],
      },
    ];
    const wrapper = await mountClosed(
      vehicle(["m1"], { fitted: { hardpoint_module: "m1" } }),
      { tab: "shields" },
    );
    await flushPromises();

    expect(
      socket(
        wrapper,
        "hardpoint_module/hardpoint_shield_generator_module",
      ).text(),
    ).toContain("Module Shield");

    modules.value = saved;
  });

  describe("swapping a module with parts fitted in it", () => {
    const shieldPath = "hardpoint_module/hardpoint_shield_generator_module";
    let saved: typeof modules.value;

    beforeEach(() => {
      saved = modules.value;
      modules.value = {
        items: [
          {
            id: "m1",
            name: "Combat Module",
            slug: "combat",
            slot: "hardpoint_module",
            hardpoints: [
              {
                id: "module-shield",
                name: "hardpoint_shield_generator_module",
                category: "shieldgenerator",
                minSize: 1,
                maxSize: 1,
                types: ["Shield"],
                component: { id: "ms", name: "Module Shield", size: "1" },
                hardpoints: [],
              },
            ],
          },
          {
            id: "m2",
            name: "Cargo Module",
            slug: "cargo",
            slot: "hardpoint_module",
            hardpoints: [],
          },
        ] as unknown as ModelModule[],
      };
      hullSlots.value = [
        {
          name: "hardpoint_module",
          hardpointId: "hull-module",
          category: "module",
          types: ["Module"],
          editable: true,
          slots: [],
        },
      ];
    });

    afterEach(() => {
      modules.value = saved;
    });

    const mountFitted = (shieldId: string) =>
      mountClosed(
        vehicle(["m1", "m2"], {
          activeLoadout: {
            id: "l1",
            name: "Hauler",
            kind: "fleetyards",
            active: true,
            items: [
              {
                slotPath: "hardpoint_module",
                itemType: "ModelModule",
                itemId: "m1",
              },
              { slotPath: shieldPath, itemType: "Component", itemId: shieldId },
            ],
          },
        }),
        { tab: "modules" },
      );

    const pickModule = async (wrapper: Wrapper, name: string) => {
      await socket(wrapper, "hardpoint_module").trigger("click");
      await flushPromises();
      await wrapper
        .findAll("[data-test='loadout-picker-option']")
        .find((option) => option.text().includes(name))!
        .trigger("click");
      await flushPromises();
    };

    const confirms = () =>
      comlinkEmit.mock.calls.filter(([event]) => event === "show-confirm");

    it("asks first, and swaps only once confirmed", async () => {
      const wrapper = await mountFitted("better-shield");
      await flushPromises();

      await pickModule(wrapper, "Cargo Module");

      expect(confirms()).toHaveLength(1);
      expect(socket(wrapper, "hardpoint_module").text()).toContain(
        "Combat Module",
      );

      (confirms()[0][1] as { onConfirm: () => void }).onConfirm();
      await flushPromises();
      await save(wrapper);

      expect(socket(wrapper, "hardpoint_module").text()).toContain(
        "Cargo Module",
      );
      expect(savedItems()).toEqual([
        { slotPath: "hardpoint_module", itemType: "ModelModule", itemId: "m2" },
      ]);
    });

    it("keeps the module and its parts when the same module is picked again", async () => {
      const wrapper = await mountFitted("better-shield");
      await flushPromises();

      await pickModule(wrapper, "Combat Module");

      expect(confirms()).toHaveLength(0);
      expect(
        wrapper
          .get("[data-test='vehicle-loadout-save']")
          .attributes("disabled"),
      ).toBeDefined();
    });
  });

  const shieldSlot = (name: string, stock: unknown) => ({
    name,
    hardpointId: `hull-${name}`,
    category: "shieldgenerator",
    minSize: 1,
    maxSize: 1,
    types: ["Shield"],
    editable: true,
    swappable: true,
    stock,
    slots: [],
  });

  it("stacks slots holding one part the game files carry as two records", async () => {
    hullSlots.value = [
      shieldSlot("hardpoint_shield_generator_left", {
        id: "as-left",
        name: "AllStop",
        size: "1",
      }),
      shieldSlot("hardpoint_shield_generator_right", {
        id: "as-right",
        name: "AllStop",
        size: "1",
      }),
    ];
    const wrapper = await mountClosed(vehicle(), { tab: "shields" });
    await flushPromises();

    expect(
      socket(wrapper, "hardpoint_shield_generator_left#stack").text(),
    ).toContain("2");
  });

  it("stacks identical slots with a count, and a pick fills every one", async () => {
    const allStop = { id: "as", name: "AllStop", size: "1" };
    const better = { id: "fr", name: "FR-66", size: "1" };
    hullSlots.value = [
      "hardpoint_shield_generator_left",
      "hardpoint_shield_generator_right",
      "hardpoint_shield_generator_top",
      "hardpoint_shield_generator_bottom",
      "hardpoint_shield_generator_rear",
    ].map((name) => shieldSlot(name, allStop));
    componentOptions.value = [
      { component: allStop, slots: [] },
      { component: better, slots: [] },
    ];
    const wrapper = await mountClosed(vehicle(), { tab: "shields" });
    await flushPromises();

    const row = socket(wrapper, "hardpoint_shield_generator_left#stack");
    expect(row.text()).toContain("5");
    expect(
      wrapper
        .find("[data-test='loadout-socket-hardpoint_shield_generator_right']")
        .exists(),
    ).toBe(false);

    await row.trigger("click");
    await flushPromises();

    // Open, the stack stays one row rather than splitting around its first slot.
    expect(
      wrapper
        .find("[data-test='loadout-socket-hardpoint_shield_generator_left']")
        .exists(),
    ).toBe(false);

    // Pointing at a part weighs it against what the whole stack holds.
    await wrapper
      .findAll("[data-test='loadout-picker-option']")
      .find((option) => option.text().includes("FR-66"))!
      .trigger("mouseenter");
    expect(
      wrapper.get("[data-test='vehicle-loadout-comparison-swap']").text(),
    ).toContain("FR-66");

    await wrapper
      .findAll("[data-test='loadout-picker-option']")
      .find((option) => option.text().includes("FR-66"))!
      .trigger("click");
    await flushPromises();
    await save(wrapper);

    expect(savedItems()).toEqual(
      [
        "hardpoint_shield_generator_left",
        "hardpoint_shield_generator_right",
        "hardpoint_shield_generator_top",
        "hardpoint_shield_generator_bottom",
        "hardpoint_shield_generator_rear",
      ].map((slotPath) => ({ slotPath, itemType: "Component", itemId: "fr" })),
    );
  });

  it("keeps apart slots with the same parts under different names inside", async () => {
    const turret = (name: string, inner: string) => ({
      name,
      hardpointId: `hull-${name}`,
      category: "turret",
      minSize: 3,
      maxSize: 3,
      types: ["Turret"],
      editable: true,
      swappable: true,
      stock: STOCK_GIMBAL,
      slots: [gunPort(inner, STOCK_GUN)],
    });
    hullSlots.value = [
      turret("hardpoint_turret_left", "turret_left"),
      turret("hardpoint_turret_right", "duel_turret_left"),
    ];
    const wrapper = await mountClosed(vehicle(), { tab: "weapons" });
    await flushPromises();

    expect(socket(wrapper, "hardpoint_turret_left").text()).toContain(
      "Stock Gimbal",
    );
    expect(socket(wrapper, "hardpoint_turret_right").text()).toContain(
      "Stock Gimbal",
    );
  });

  it("stacks inside a stack, and a pick there fills it under every member", async () => {
    const gimbal = (name: string) => ({
      name,
      hardpointId: `port-${name}`,
      category: "weapon_mounts",
      minSize: 3,
      maxSize: 3,
      types: ["Turret"],
      editable: false,
      stock: STOCK_GIMBAL,
      slots: [gunPort("hardpoint_class_2", STOCK_GUN)],
    });
    const turret = (name: string) => ({
      name,
      hardpointId: `hull-${name}`,
      category: "turret",
      minSize: 3,
      maxSize: 3,
      types: ["Turret"],
      editable: false,
      stock: { id: "rt", name: "Remote Turret", size: "3" },
      slots: [gimbal("turret_left"), gimbal("turret_right")],
    });
    hullSlots.value = [
      turret("hardpoint_remote_turret_left"),
      turret("hardpoint_remote_turret_right"),
    ];
    componentOptions.value = [
      { component: STOCK_GUN, slots: [] },
      { component: OTHER_GUN, slots: [] },
    ];
    const wrapper = await mountClosed(vehicle(), { tab: "weapons" });
    await flushPromises();

    expect(
      socket(wrapper, "hardpoint_remote_turret_left#stack").text(),
    ).toContain("2");

    // The gun row of the stack within the stack, not the first turret's own.
    await choose(
      wrapper,
      "hardpoint_remote_turret_left/turret_left/hardpoint_class_2#stack#stack",
      "Other Gun",
    );
    await save(wrapper);

    expect(
      (savedItems() as { slotPath: string }[]).map((item) => item.slotPath),
    ).toEqual([
      "hardpoint_remote_turret_left/turret_left/hardpoint_class_2",
      "hardpoint_remote_turret_left/turret_right/hardpoint_class_2",
      "hardpoint_remote_turret_right/turret_left/hardpoint_class_2",
      "hardpoint_remote_turret_right/turret_right/hardpoint_class_2",
    ]);
  });

  it("stacks even two identical slots", async () => {
    const allStop = { id: "as", name: "AllStop", size: "1" };
    hullSlots.value = [
      shieldSlot("hardpoint_shield_generator_left", allStop),
      shieldSlot("hardpoint_shield_generator_right", allStop),
    ];
    const wrapper = await mountClosed(vehicle(), { tab: "shields" });
    await flushPromises();

    expect(
      socket(wrapper, "hardpoint_shield_generator_left#stack").text(),
    ).toContain("2");
  });

  it("shows a spinner, not the last slot's parts, while a slot's parts load", async () => {
    componentOptions.value = [{ component: OTHER_GUN, slots: [] }];
    optionsStale.value = true;
    const wrapper = await mountClosed(vehicle(), { tab: "weapons" });
    await flushPromises();

    await socket(wrapper, "hardpoint_gun_nose/hardpoint_class_2").trigger(
      "click",
    );
    await flushPromises();

    expect(wrapper.find("[data-test='loadout-picker-loading']").exists()).toBe(
      true,
    );
    expect(wrapper.findAll("[data-test='loadout-picker-option']")).toHaveLength(
      0,
    );
  });

  it("lists under a module what it brings, a rack's missile slots included", async () => {
    const saved = modules.value;
    modules.value = {
      items: [
        {
          id: "m1",
          name: "Combat Module",
          slug: "combat",
          slot: "hardpoint_module",
          hardpoints: [
            {
              id: "module-rack",
              name: "hardpoint_missile_rack",
              category: "missile_racks",
              minSize: 2,
              maxSize: 2,
              types: ["MissileLauncher"],
              component: {
                id: "rack",
                name: "Module Rack",
                size: "2",
                hardpoints: [
                  {
                    id: "rack-port",
                    name: "missile_01_attach",
                    category: "weapons",
                    minSize: 1,
                    maxSize: 1,
                    types: ["Missile"],
                    component: { id: "ms", name: "Spark I", size: "1" },
                    hardpoints: [],
                  },
                ],
              },
              hardpoints: [],
            },
          ],
        },
      ] as unknown as ModelModule[],
    };
    hullSlots.value = [
      {
        name: "hardpoint_module",
        hardpointId: "hull-module",
        category: "module",
        types: ["Module"],
        editable: true,
        slots: [],
      },
    ];
    const fitted = vehicle(["m1"], { fitted: { hardpoint_module: "m1" } });

    const modulesTab = await mountClosed(fitted, { tab: "modules" });
    await flushPromises();
    expect(socket(modulesTab, "hardpoint_module").text()).toContain(
      "Module Rack",
    );

    const missiles = await mountClosed(fitted, { tab: "missiles" });
    await flushPromises();
    expect(
      socket(
        missiles,
        "hardpoint_module/hardpoint_missile_rack/missile_01_attach",
      ).text(),
    ).toContain("Spark I");

    modules.value = saved;
  });

  it("leaves out ports for parts no loadout fits, but keeps a drive's jump drive", async () => {
    hullSlots.value = [
      {
        name: "hardpoint_radar",
        hardpointId: "hull-radar",
        category: "radar",
        types: ["Radar"],
        editable: true,
        stock: { id: "r1", name: "Capston", size: "1" },
        slots: [
          {
            name: "batteryport",
            hardpointId: "battery",
            types: ["Battery"],
            editable: true,
            slots: [],
          },
        ],
      },
      {
        name: "hardpoint_quantum_drive",
        hardpointId: "hull-qd",
        category: "quantumdrive",
        types: ["QuantumDrive"],
        editable: true,
        stock: { id: "q1", name: "Atlas", size: "1" },
        slots: [
          {
            name: "hardpoint_jump_drive",
            hardpointId: "jump",
            types: ["JumpDrive"],
            editable: true,
            stock: { id: "j1", name: "Explorer", size: "1" },
            slots: [],
          },
        ],
      },
    ];
    const radar = await mountClosed(vehicle(), { tab: "radar" });
    await flushPromises();
    expect(
      radar
        .find("[data-test='loadout-socket-hardpoint_radar/batteryport']")
        .exists(),
    ).toBe(false);

    const quantum = await mountClosed(vehicle(), { tab: "quantumDrives" });
    await flushPromises();
    expect(
      socket(quantum, "hardpoint_quantum_drive/hardpoint_jump_drive").text(),
    ).toContain("Explorer");
  });

  it("keeps a tab open on a slot the game locks, and disables the slot", async () => {
    hullSlots.value = [
      {
        ...shieldSlot("hardpoint_lifesupport", {
          id: "ls",
          name: "ComfortAir",
          size: "1",
        }),
        category: "lifesupport",
        types: ["LifeSupportGenerator"],
        editable: false,
      },
    ];
    const wrapper = await mountClosed(vehicle(), { tab: "lifeSupport" });
    await flushPromises();

    expect(
      wrapper
        .findAllComponents({ name: "FormTab" })
        .find((tab) => tab.props("id") === "lifeSupport")
        ?.props("disabled"),
    ).toBe(false);
    expect(
      socket(wrapper, "hardpoint_lifesupport").attributes("role"),
    ).toBeUndefined();
    expect(socket(wrapper, "hardpoint_lifesupport").text()).toContain(
      "labels.loadoutPicker.fixedByShip",
    );
  });

  it("says on a slot that nothing but its stock part fits", async () => {
    hullSlots.value = [
      {
        ...shieldSlot("hardpoint_lifesupport", {
          id: "ls",
          name: "ComfortAir",
          size: "1",
        }),
        category: "lifesupport",
        types: ["LifeSupportGenerator"],
        swappable: false,
      },
    ];
    const wrapper = await mountClosed(vehicle(), { tab: "lifeSupport" });
    await flushPromises();

    expect(socket(wrapper, "hardpoint_lifesupport").text()).toContain(
      "labels.loadoutPicker.noOtherPart",
    );
  });

  it("counts a gun whose port names no category in the weapon figures", async () => {
    const gun = {
      id: "gun-dps",
      name: "Damage Gun",
      size: "3",
      category: "weapons",
      type: "WeaponGun",
      typeData: { fireRate: 600, damagePerShot: { energy: 10 } },
    };
    hullSlots.value = [
      {
        name: "hardpoint_gun_nose",
        hardpointId: "hull-nose",
        category: "weapon_mounts",
        minSize: 3,
        maxSize: 3,
        types: ["Turret"],
        editable: true,
        stock: STOCK_GIMBAL,
        slots: [{ ...gunPort("hardpoint_class_2", gun), category: "unknown" }],
      },
    ];
    modelHardpoints.value = [
      {
        id: "hp-nose",
        name: "hardpoint_gun_nose",
        category: "weapon_mounts",
        component: STOCK_GIMBAL,
        hardpoints: [],
      },
    ];
    const wrapper = await mountClosed(vehicle(), { tab: "weapons" });
    await flushPromises();

    expect(
      wrapper.get("[data-test='vehicle-loadout-metric-dps']").text(),
    ).toContain("100");
  });

  it("disables a category the ship has no slots for", async () => {
    const wrapper = await mountClosed(vehicle(), { tab: "weapons" });
    await flushPromises();

    expect(
      wrapper
        .findAllComponents({ name: "FormTab" })
        .find((tab) => tab.props("id") === "shields")
        ?.props("disabled"),
    ).toBe(true);
  });

  it("draws the ship's servicing areas on the holo on demand, and picks out the one under the pointer", async () => {
    const wrapper = await mountClosed(vehicle());
    await flushPromises();

    const preview = wrapper.findComponent({ name: "LoadoutPreview" });
    const toggle = "[data-test='vehicle-loadout-servicing-areas-toggle']";

    preview.vm.$emit("available", true);
    await flushPromises();

    expect(wrapper.find(toggle).exists()).toBe(false);

    preview.vm.$emit("servicingAreas", [
      {
        key: "int_body_rear.socpak#RepairZone",
        name: null,
        index: 1,
        position: [0, 0.8, 28.2],
        rotation: [0, 0, 0, 1],
        size: [12, 12, 14],
        width: 12,
        length: 14,
        height: 12,
      },
    ]);
    await flushPromises();

    expect(preview.props("servicingAreas")).toBe(false);

    await wrapper.get(toggle).trigger("click");

    expect(preview.props("servicingAreas")).toBe(true);

    const row = wrapper.get("[data-test='vehicle-loadout-servicing-areas-1']");

    expect(row.text()).toContain("model.servicingArea");
    expect(row.text()).toContain("14 × 12 × 12 m");

    await row.trigger("mouseenter");

    expect(preview.props("highlightedArea")).toBe(
      "int_body_rear.socpak#RepairZone",
    );

    await row.trigger("mouseleave");

    expect(preview.props("highlightedArea")).toBeUndefined();

    await row.trigger("focus");

    expect(preview.props("highlightedArea")).toBe(
      "int_body_rear.socpak#RepairZone",
    );

    await wrapper.get(toggle).trigger("click");

    expect(preview.props("highlightedArea")).toBeUndefined();
  });

  it("offers the cargo grids and doors the holo has, and switches them", async () => {
    const wrapper = await mountClosed(vehicle());
    await flushPromises();

    const preview = wrapper.findComponent({ name: "LoadoutPreview" });
    const cargo = "[data-test='vehicle-loadout-cargo-grids-toggle']";
    const doors = "[data-test='vehicle-loadout-doors-toggle']";

    preview.vm.$emit("available", true);
    preview.vm.$emit("overlays", { cargoGrids: true, doors: false });
    await flushPromises();

    expect(wrapper.find(doors).exists()).toBe(false);
    expect(preview.props("cargoGrids")).toBe(false);

    await wrapper.get(cargo).trigger("click");

    expect(preview.props("cargoGrids")).toBe(true);

    preview.vm.$emit("overlays", { cargoGrids: true, doors: true });
    await flushPromises();

    expect(preview.props("doorsOpen")).toBe(false);

    await wrapper.get(doors).trigger("click");

    expect(preview.props("doorsOpen")).toBe(true);
  });
  describe("on a ship model, with no ship in the hangar", () => {
    const shipModel = () => ({ ...vehicle().model, id: "model-1" });

    afterEach(() => {
      signedIn.value = true;
    });

    it("saves the fitting as the reader's loadout for the model", async () => {
      const wrapper = await mountWithDefaults(Component, {
        props: { model: shipModel(), editable: true, newLoadout: true },
      });
      await openPicker(wrapper);
      await flushPromises();

      expect(wrapper.find("[data-test='toggle-loadoutActive']").exists()).toBe(
        false,
      );

      await pick(wrapper, 0);
      await save(wrapper);

      expect(createLoadout).toHaveBeenCalledWith(
        expect.objectContaining({
          modelId: "model-1",
          kind: "fleetyards",
          public: false,
        }),
      );
      expect(createVehicleLoadout).not.toHaveBeenCalled();
      expect(activateVehicleLoadout).not.toHaveBeenCalled();
      expect(comlinkEmit).toHaveBeenCalledWith("close-modal", true);
    });

    it("lets a visitor fit the ship and keeps the fitting for after signing in", async () => {
      signedIn.value = false;
      const wrapper = await mountWithDefaults(Component, {
        props: { model: shipModel(), editable: true, newLoadout: true },
      });
      await openPicker(wrapper);
      await flushPromises();
      await pick(wrapper, 0);

      expect(wrapper.find("[data-test='vehicle-loadout-save']").exists()).toBe(
        false,
      );
      expect(
        wrapper.find("[data-test='vehicle-loadout-identity']").exists(),
      ).toBe(false);

      const { useLoadoutDraftStore } =
        await import("@/frontend/stores/loadoutDraft");
      const keep = vi.spyOn(useLoadoutDraftStore(), "keep");

      await wrapper
        .get("[data-test='vehicle-loadout-sign-in']")
        .trigger("click");

      const [slug, draft] = keep.mock.calls[0];
      expect(slug).toBe("retaliator");
      expect(Object.values(draft.fittedModules)).toContain("m1");
      expect(routerPush).toHaveBeenCalledWith({ name: "login" });
      expect(createLoadout).not.toHaveBeenCalled();
    });

    it("opens a kept fitting ready to save", async () => {
      const wrapper = await mountWithDefaults(Component, {
        props: {
          model: shipModel(),
          editable: true,
          newLoadout: true,
          draft: {
            fittedModules: { hardpoint_module: "m2" },
            fittedComponents: {},
            craftedComponents: {},
          },
        },
      });
      await flushPromises();
      await save(wrapper);

      expect(createLoadout).toHaveBeenCalledWith(
        expect.objectContaining({
          items: expect.arrayContaining([
            expect.objectContaining({
              slotPath: "hardpoint_module",
              itemId: "m2",
            }),
          ]),
        }),
      );
    });
  });
});
