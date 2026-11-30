import { describe, expect, it, vi } from "vitest";
import { flushPromises, mount } from "@vue/test-utils";

const createMutation = vi.fn(() => Promise.resolve({ slug: "job-1" }));
const updateMutation = vi.fn(() => Promise.resolve({ slug: "job-1" }));

const destinations = vi.hoisted(() => ({
  value: [] as Record<string, unknown>[],
}));
const destinationParams = vi.hoisted(() => ({
  value: undefined as { value: Record<string, unknown> } | undefined,
}));

// Mocked as a module, not stubbed at mount: the real one reaches HoloViewer and
// pulls three.js in, which does not resolve under vitest.
vi.mock("@/shared/components/base/FormFileInput/index.vue", () => ({
  default: {
    name: "FormFileInput",
    props: [
      "modelValue",
      "file",
      "previewSrc",
      "presetValue",
      "presetCatalogue",
      "presetGroup",
    ],
    emits: ["update:modelValue", "update:presetValue"],
    template: "<div />",
  },
}));

vi.mock("@/services/fyApi", () => ({
  FleetContractKindEnum: {
    TRANSPORT: "transport",
    PROCUREMENT: "procurement",
    CRAFTING: "crafting",
    MISSION: "mission",
  },
  FleetContractDestinationHolderEnum: { FLEET: "fleet", USER: "user" },
  FleetContractRewardTypeEnum: {
    FIXED: "fixed",
    PER_UNIT: "per_unit",
    NONE: "none",
  },
  useFleetInventories: () => ({ data: { value: { items: [] } } }),
  useFleetContractDestinations: (
    _fleetSlug: unknown,
    params: { value: Record<string, unknown> },
  ) => {
    destinationParams.value = params;
    return { data: destinations };
  },
  useCreateFleetContract: () => ({ mutateAsync: createMutation }),
  useUpdateFleetContract: () => ({ mutateAsync: updateMutation }),
  gameMissions: vi.fn(() => Promise.resolve({ items: [] })),
}));

vi.mock("@/shared/composables/useI18n", () => ({
  useI18n: () => ({
    t: (key: string, params?: Record<string, string>) =>
      params ? `${key}(${Object.values(params).join(",")})` : key,
  }),
}));

vi.mock("@/shared/composables/useAppNotifications", () => ({
  useAppNotifications: () => ({
    displaySuccess: vi.fn(),
    displayAlert: vi.fn(),
  }),
}));

vi.mock("@/shared/composables/useComlink", () => ({
  useComlink: () => ({ emit: vi.fn(), on: vi.fn() }),
}));

const routerPush = vi.hoisted(() => vi.fn());

vi.mock("vue-router", () => ({ useRouter: () => ({ push: routerPush }) }));

const session = vi.hoisted(() => ({ currentUser: { id: "reader" } }));

vi.mock("@/frontend/stores/session", () => ({
  useSessionStore: () => session,
}));

vi.mock("@/frontend/composables/useSquadronVisibility", () => ({
  useSquadronVisibility: () => ({
    withSquadronChoice: <T>(options: T[]) => options,
  }),
}));

import ContractForm from "./index.vue";

const FLEET = { slug: "black-sun", name: "Black Sun" };

const mountForm = (contract?: Record<string, unknown>) =>
  mount(ContractForm, {
    props: { fleet: FLEET as never, contract: contract as never },
    global: {
      stubs: {
        FormTabs: { template: "<div><slot /></div>" },
        FormTab: { template: "<div><slot /></div>" },
        FormActions: true,
        FormInput: true,
        FormTextarea: true,
        FormToggle: true,
        FormDateTime: true,
        BaseSelect: true,
      },
    },
  });

const field = (wrapper: ReturnType<typeof mountForm>) =>
  wrapper.getComponent({ name: "FormFileInput" });

const vm = (wrapper: ReturnType<typeof mountForm>) =>
  wrapper.vm as unknown as {
    coverImage: string | null | undefined;
    coverImagePreset: string | null;
    kind: string;
  };

const SAVED_COVER = {
  slug: "job-1",
  kind: "transport",
  coverImage: { url: "/saved.png", smallUrl: "/saved-small.png" },
  coverImagePreset: null,
};

describe("ContractForm cover", () => {
  /*
   * The field owns the choosing now -- it draws the preset where the picture
   * goes and clears whatever it is replacing. What is left here is the wiring:
   * whatever it says has to reach the payload, because `useContractCover`
   * prefers an attachment over any preset and a cover left attached would make
   * choosing one look like it did nothing.
   */
  it("detaches a saved cover when the field says a preset replaced it", async () => {
    const wrapper = mountForm(SAVED_COVER);
    const input = field(wrapper);

    await input.vm.$emit("update:modelValue", null);
    await input.vm.$emit("update:presetValue", "transport_alt1");

    expect(vm(wrapper).coverImagePreset).toBe("transport_alt1");
    expect(vm(wrapper).coverImage).toBeNull();
  });

  // Nothing attached, nothing to detach: the field says so by not asking, and
  // the key stays absent rather than removing a cover that was never there.
  it("asks to detach nothing when there is no saved cover", async () => {
    const wrapper = mountForm({ slug: "job-1", kind: "transport" });

    await field(wrapper).vm.$emit("update:presetValue", "transport");

    expect(vm(wrapper).coverImage).toBeUndefined();
  });

  /*
   * Removing the preset does not put the saved cover back, and must not: the
   * field stopped showing that cover the moment a preset replaced it, so
   * restoring it on submit would save something the control never displayed.
   * What the author is left looking at is an empty field, which is what they
   * get.
   */
  it("clears the preset without reviving the cover it replaced", async () => {
    const wrapper = mountForm(SAVED_COVER);
    const input = field(wrapper);

    await input.vm.$emit("update:modelValue", null);
    await input.vm.$emit("update:presetValue", "transport");

    expect(vm(wrapper).coverImage).toBeNull();

    await input.vm.$emit("update:presetValue", null);

    expect(vm(wrapper).coverImagePreset).toBeNull();
    expect(vm(wrapper).coverImage).toBeNull();
  });

  /*
   * The order that hid the problem the grid had: picking first wrote the same
   * `null` the author's own clear writes, so a clear afterwards changed nothing
   * visible and the form went on believing the `null` was its own.
   *
   * Nothing has to tell them apart here. Removing a preset restores nothing, so
   * there is only ever one `null` and it always means what the field is showing:
   * no picture.
   */
  it("keeps a clear the author made after picking a preset", async () => {
    const wrapper = mountForm(SAVED_COVER);
    const input = field(wrapper);

    await input.vm.$emit("update:presetValue", "transport");
    // What the field emits when its clear button is used.
    await input.vm.$emit("update:modelValue", null);
    await input.vm.$emit("update:presetValue", null);

    expect(vm(wrapper).coverImage).toBeNull();
  });

  /*
   * An upload made after a preset was picked outranks it, and removing the
   * preset must not take the upload with it. The field retires the preset by
   * itself when a file lands, so the two never reach the payload together --
   * this is the form keeping its side of that.
   */
  it("keeps an upload made after the preset was picked", async () => {
    const wrapper = mountForm(SAVED_COVER);
    const input = field(wrapper);

    await input.vm.$emit("update:presetValue", "transport");
    await input.vm.$emit("update:modelValue", "signed-id-1");
    await input.vm.$emit("update:presetValue", null);

    expect(vm(wrapper).coverImage).toBe("signed-id-1");
    expect(vm(wrapper).coverImagePreset).toBeNull();
  });

  // The reverse of what the grid did. It only ever offered the current kind's
  // art, so a preset naming another kind could only be a leftover; the picker
  // offers every kind and says so, which makes it a choice.
  it("keeps a preset the new kind does not file under itself", async () => {
    const wrapper = mountForm(SAVED_COVER);

    await field(wrapper).vm.$emit("update:presetValue", "transport_alt1");

    vm(wrapper).kind = "crafting";
    await wrapper.vm.$nextTick();

    expect(vm(wrapper).coverImagePreset).toBe("transport_alt1");
  });

  it("opens the picker on the kind the form is editing", async () => {
    const wrapper = mountForm(SAVED_COVER);

    expect(field(wrapper).props("presetCatalogue")).toBe("contracts");
    expect(field(wrapper).props("presetGroup")).toBe("transport");

    vm(wrapper).kind = "crafting";
    await wrapper.vm.$nextTick();

    expect(field(wrapper).props("presetGroup")).toBe("crafting");
  });
});

describe("ContractForm destination", () => {
  const DEPOT = {
    id: "depot",
    name: "Depot",
    slug: "depot",
    location: "Area 18",
    holder: "fleet",
  };
  const LOCKER = {
    id: "locker",
    name: "Locker",
    slug: "locker",
    location: null,
    holder: "user",
  };

  const destinationSelect = (wrapper: ReturnType<typeof mountForm>) =>
    wrapper
      .findAllComponents({ name: "BaseSelect" })
      .find((select) => select.attributes("name") === "destination")!;

  const submitted = async (wrapper: ReturnType<typeof mountForm>) => {
    await wrapper.find("form").trigger("submit");
    await flushPromises();

    return (
      (createMutation.mock.calls.at(-1) as unknown[] | undefined) ??
      (updateMutation.mock.calls.at(-1) as unknown[])
    )[0] as {
      data: Record<string, unknown>;
    };
  };

  // Grouped by whose inventory it is, personal first, so one of the member's
  // own can never be mistaken for the fleet's.
  it("offers what the API says the reader may choose, grouped by whose it is", () => {
    destinations.value = [DEPOT, LOCKER];

    const select = destinationSelect(mountForm());
    const options = select.props("options") as {
      value: string;
      label: string;
      category: string;
    }[];

    expect(options).toEqual([
      {
        value: "user:locker",
        label: "labels.fleets.contracts.myHangarInventory(Locker)",
        category: "labels.fleets.contracts.destinationGroups.personal",
      },
      {
        value: "fleet:depot",
        label: "Depot — Area 18",
        category: "labels.fleets.contracts.destinationGroups.fleet",
      },
    ]);
    expect(select.props("unsorted")).toBe(true);
  });

  it("sends an own inventory as destinationInventoryId and clears the fleet one", async () => {
    createMutation.mockClear();
    destinations.value = [LOCKER];
    const wrapper = mountForm();

    await destinationSelect(wrapper).vm.$emit(
      "update:modelValue",
      "user:locker",
    );

    expect(
      wrapper.find("[data-test='contract-destination-hint']").exists(),
    ).toBe(true);

    const { data } = await submitted(wrapper);

    expect(data.destinationInventoryId).toBe("locker");
    expect(data.destinationFleetInventoryId).toBeNull();
  });

  it("sends a fleet inventory as destinationFleetInventoryId", async () => {
    createMutation.mockClear();
    destinations.value = [DEPOT];
    const wrapper = mountForm();

    await destinationSelect(wrapper).vm.$emit(
      "update:modelValue",
      "fleet:depot",
    );

    expect(
      wrapper.find("[data-test='contract-destination-hint']").exists(),
    ).toBe(false);

    const { data } = await submitted(wrapper);

    expect(data.destinationFleetInventoryId).toBe("depot");
    expect(data.destinationInventoryId).toBeNull();
  });

  // The API decides whose inventories are offered, so it has to know which
  // contract is being edited -- without it an editor would be offered their
  // own, which the model refuses on another author's contract.
  it("names the contract being edited when asking for destinations", () => {
    mountForm({ slug: "job-1", kind: "procurement" });

    expect(destinationParams.value?.value).toEqual({ contractSlug: "job-1" });

    mountForm();

    expect(destinationParams.value?.value).toEqual({});
  });

  // The own-inventory hint promises the reader accepts the deliveries, which
  // is only true of an inventory the API offered them.
  it("tells another editor the author accepts deliveries into a kept hangar", () => {
    destinations.value = [DEPOT];
    const wrapper = mountForm({
      slug: "job-1",
      kind: "procurement",
      destination: LOCKER,
      createdBy: { id: "author", username: "Ada" },
    });

    expect(
      wrapper.find("[data-test='contract-destination-hint']").exists(),
    ).toBe(false);
    expect(
      wrapper.find("[data-test='contract-destination-author-hint']").text(),
    ).toBe("labels.fleets.contracts.toAuthorHint(Ada)");
  });

  // The options arrive in their own request, so being missing from them
  // says nothing about who the reader is.
  it("tells the author they accept deliveries before the options load", () => {
    destinations.value = [];
    const wrapper = mountForm({
      slug: "job-1",
      kind: "procurement",
      destination: LOCKER,
      createdBy: { id: "reader", username: "Ada" },
    });

    expect(
      wrapper.find("[data-test='contract-destination-hint']").exists(),
    ).toBe(true);
    expect(
      wrapper.find("[data-test='contract-destination-author-hint']").exists(),
    ).toBe(false);
  });

  // Somebody else editing still sees where it delivers, and keeps it by not
  // touching the field.
  it("keeps the author's inventory in the list for another editor", async () => {
    createMutation.mockClear();
    updateMutation.mockClear();
    destinations.value = [DEPOT];
    const wrapper = mountForm({
      slug: "job-1",
      kind: "procurement",
      destination: LOCKER,
      createdBy: { id: "author", username: "Ada" },
    });

    const options = destinationSelect(wrapper).props("options") as {
      value: string;
      label: string;
    }[];

    expect(options[0]).toEqual({
      value: "user:locker",
      label: "labels.fleets.contracts.authorHangarInventory(Locker,Ada)",
      category: "labels.fleets.contracts.destinationGroups.personal",
    });

    const { data } = await submitted(wrapper);

    expect(data.destinationInventoryId).toBe("locker");
  });
});

describe("ContractForm reward", () => {
  const select = (wrapper: ReturnType<typeof mountForm>, name: string) =>
    wrapper
      .findAllComponents({ name: "BaseSelect" })
      .find((component) => component.attributes("name") === name)!;

  const rewardInput = (wrapper: ReturnType<typeof mountForm>) =>
    wrapper.find("[data-test='contract-reward']");

  const submitted = async (wrapper: ReturnType<typeof mountForm>) => {
    await wrapper.find("form").trigger("submit");
    await flushPromises();

    return (
      (createMutation.mock.calls.at(-1) as unknown[] | undefined) ??
      (updateMutation.mock.calls.at(-1) as unknown[])
    )[0] as {
      data: Record<string, unknown>;
    };
  };

  // Leaving it open is what makes the API ask: nothing may read as "no reward"
  // unless somebody picked it.
  it("chooses no reward type for a new contract", () => {
    const wrapper = mountForm();

    expect(select(wrapper, "rewardType").props("modelValue")).toBeNull();
    expect(rewardInput(wrapper).exists()).toBe(false);
  });

  it("asks for an amount once a fixed reward is chosen", async () => {
    const wrapper = mountForm();

    await select(wrapper, "rewardType").vm.$emit("update:modelValue", "fixed");

    expect(rewardInput(wrapper).attributes("label")).toBe(
      "labels.fleets.contracts.reward",
    );
  });

  // Goods differ in worth, so the rate is asked for on each line instead.
  it("asks for no amount on a contract paying per unit", async () => {
    const wrapper = mountForm();

    await select(wrapper, "rewardType").vm.$emit(
      "update:modelValue",
      "per_unit",
    );

    expect(rewardInput(wrapper).exists()).toBe(false);
    expect(
      wrapper.find("[data-test='contract-reward-per-unit-hint']").exists(),
    ).toBe(true);
    expect(wrapper.emitted("reward-type-change")?.at(-1)).toEqual(["per_unit"]);
  });

  it("sends no amount once a total becomes per-line rates", async () => {
    updateMutation.mockClear();
    const wrapper = mountForm({
      slug: "job-1",
      kind: "procurement",
      rewardType: "fixed",
      reward: "120000.0",
    });

    await select(wrapper, "rewardType").vm.$emit(
      "update:modelValue",
      "per_unit",
    );

    const { data } = await submitted(wrapper);

    expect(data.rewardType).toBe("per_unit");
    expect(data.reward).toBe("0");
  });

  it("sends no amount for a contract that pays nothing", async () => {
    updateMutation.mockClear();
    const wrapper = mountForm({
      slug: "job-1",
      kind: "procurement",
      rewardType: "fixed",
      reward: "5000.0",
    });

    await select(wrapper, "rewardType").vm.$emit("update:modelValue", "none");

    expect(rewardInput(wrapper).exists()).toBe(false);

    const { data } = await submitted(wrapper);

    expect(data.rewardType).toBe("none");
    expect(data.reward).toBe("0");
  });
});

describe("ContractForm mission", () => {
  const select = (wrapper: ReturnType<typeof mountForm>, name: string) =>
    wrapper
      .findAllComponents({ name: "BaseSelect" })
      .find((component) => component.attributes("name") === name);

  const MISSION_DRAFT = {
    slug: "strike-group",
    kind: "mission",
    rewardType: "fixed",
    reward: "50000.0",
    gameMission: { id: "mission-1", name: "Strike Group", slug: "strike" },
  };

  it("asks for a mission instead of a destination", () => {
    const wrapper = mountForm(MISSION_DRAFT);

    expect(select(wrapper, "gameMissionId")?.props("modelValue")).toBe(
      "mission-1",
    );
    expect(select(wrapper, "destination")).toBeUndefined();
  });

  it("asks for no mission on a goods contract", () => {
    const wrapper = mountForm();

    expect(select(wrapper, "gameMissionId")).toBeUndefined();
    expect(select(wrapper, "destination")).toBeDefined();
  });

  // Nothing is delivered, so there is no quantity a rate could be paid on.
  it("offers no per-unit reward and drops one picked before", async () => {
    const wrapper = mountForm();

    await select(wrapper, "rewardType")!.vm.$emit(
      "update:modelValue",
      "per_unit",
    );
    await select(wrapper, "kind")!.vm.$emit("update:modelValue", "mission");
    await flushPromises();

    const offered = select(wrapper, "rewardType")!
      .props("options")
      .map((option: { value: string }) => option.value);

    expect(offered).toEqual(["fixed", "none"]);
    expect(select(wrapper, "rewardType")!.props("modelValue")).toBeNull();
  });

  it("sends the mission and no destination", async () => {
    updateMutation.mockClear();
    const wrapper = mountForm(MISSION_DRAFT);

    await wrapper.find("form").trigger("submit");
    await flushPromises();

    const { data } = (updateMutation.mock.calls.at(-1) as unknown[])[0] as {
      data: Record<string, unknown>;
    };

    expect(data.gameMissionId).toBe("mission-1");
    expect(data.destinationFleetInventoryId).toBeNull();
    expect(data.destinationInventoryId).toBeNull();
  });
});

describe("ContractForm save", () => {
  // A new title moves the slug, so the one the form was opened with no
  // longer finds the contract -- publishing from the page it lands on 404s.
  it("lands on the contract under the slug the save returned", async () => {
    updateMutation.mockResolvedValueOnce({ slug: "renamed-job" });
    routerPush.mockClear();
    const wrapper = mountForm({
      slug: "job-1",
      kind: "procurement",
      rewardType: "none",
    });

    await wrapper.find("form").trigger("submit");
    await flushPromises();

    expect(updateMutation).toHaveBeenLastCalledWith(
      expect.objectContaining({ slug: "job-1" }),
    );
    expect(routerPush).toHaveBeenCalledWith({
      name: "fleet-contract",
      params: { slug: "black-sun", contract: "renamed-job" },
    });
  });
});
