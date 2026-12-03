import { afterEach, describe, expect, it, vi } from "vitest";
import { mount, flushPromises } from "@vue/test-utils";
import { createTestingPinia } from "@pinia/testing";
import { VueQueryPlugin } from "@tanstack/vue-query";
import TransferModal from "./index.vue";

vi.mock("@/services/fyApi/services/fleet-members/fleet-members", () => ({
  fleetMembers: vi.fn().mockResolvedValue({ items: [] }),
}));
import { fleetMembers } from "@/services/fyApi/services/fleet-members/fleet-members";

const openContracts = { value: [] as { id: string; title: string }[] };

vi.mock("@/services/fyApi/services/contracts/contracts", async (original) => ({
  ...(await original<Record<string, unknown>>()),
  useFleetContracts: () => ({
    data: computed(() => ({ items: openContracts.value })),
  }),
}));
import type { InventoryStockPosition } from "@/services/fyApi";
import type { TransferTargetOption } from "./types";

const position = (
  overrides: Partial<InventoryStockPosition> = {},
): InventoryStockPosition =>
  ({
    id: "pos-1",
    slug: "titanium--commodity--scu",
    name: "Titanium",
    category: "commodity",
    unit: "scu",
    netQuantity: 96,
    entriesCount: 1,
    ...overrides,
  }) as InventoryStockPosition;

const immediateTarget: TransferTargetOption = {
  kind: "inventory",
  value: "inventory:other",
  label: "Locker",
  needsAnswer: false,
  payload: { inventoryId: "other" },
};

const pendingTarget: TransferTargetOption = {
  kind: "fleet",
  value: "fleet:crew",
  label: "Crew (fleet)",
  needsAnswer: true,
  payload: { recipientFleetSlug: "crew" },
};

// A wrapper left mounted keeps its pinia alive and the next test asserts
// against a second store, passing either way.
let wrapper: ReturnType<typeof mount> | undefined;

afterEach(() => {
  wrapper?.unmount();
  wrapper = undefined;
});

const build = async (
  positions: InventoryStockPosition[],
  targets: TransferTargetOption[] = [immediateTarget],
  onSend = vi.fn().mockResolvedValue(undefined),
  memberFleets: { value: string; label: string }[] = [],
  actingForFleet = false,
) => {
  // Attached, so the footer button reaches its form through the form attribute.
  wrapper = mount(TransferModal, {
    attachTo: document.body,
    props: {
      source: { id: "src", name: "Caterpillar" },
      positions,
      targets,
      memberFleets,
      actingForFleet,
      onSend,
    },
    global: {
      plugins: [
        createTestingPinia({
          initialState: {
            user: { user: { id: 1, email: "", enabledFeatures: [] } },
          },
        }),
        VueQueryPlugin,
      ],
      stubs: {
        Modal: { template: "<div><slot /><slot name='footer' /></div>" },
        Empty: { template: "<div class='empty' />" },
        BaseSelect: true,
      },
      directives: { Tooltip: {} },
    },
  });

  await flushPromises();

  return { wrapper, onSend };
};

describe("TransferModal", () => {
  it("offers only positions that hold something", async () => {
    await build([
      position(),
      position({ id: "pos-2", slug: "empty--commodity--scu", netQuantity: 0 }),
    ]);

    expect(
      wrapper!
        .find('[data-test="transfer-line-titanium--commodity--scu"]')
        .exists(),
    ).toBe(true);
    expect(
      wrapper!
        .find('[data-test="transfer-line-empty--commodity--scu"]')
        .exists(),
    ).toBe(false);
  });

  // The reader already chose these rows in the list, so they are going.
  it("starts every chosen line at its full quantity", async () => {
    const { onSend } = await build([position()]);

    await wrapper!.find('[data-test="transfer-submit"]').trigger("click");
    await flushPromises();

    expect(onSend).toHaveBeenCalledWith(
      expect.objectContaining({
        sourceInventoryId: "src",
        lines: [{ positionId: "pos-1", quantity: 96 }],
        inventoryId: "other",
      }),
    );
  });

  // One position can arrive as several rows -- `current_stock` groups per
  // lot -- and each is moved as the lot it is, never as the position: the
  // server would otherwise spend the amount lowest grade first.
  it("keeps each grade of a position as its own line, sent with its grade", async () => {
    const { onSend } = await build([
      position({ netQuantity: 60, quality: 120 } as never),
      position({ netQuantity: 36, quality: 786 } as never),
    ]);

    expect(wrapper!.findAll(".transfer-line")).toHaveLength(2);
    expect(
      wrapper!
        .find('[data-test="transfer-line-lot-titanium--commodity--scu--q786"]')
        .exists(),
    ).toBe(true);

    await wrapper!.find('[data-test="transfer-submit"]').trigger("click");
    await flushPromises();

    expect(onSend).toHaveBeenCalledWith(
      expect.objectContaining({
        lines: [
          { positionId: "pos-1", quantity: 60, quality: 120 },
          { positionId: "pos-1", quantity: 36, quality: 786 },
        ],
      }),
    );
  });

  it("tells several grades of a non-commodity position apart", async () => {
    await build([
      position({
        slug: "medpen--consumable--units",
        category: "consumable",
        netQuantity: 8,
        quality: 200,
      } as never),
      position({
        slug: "medpen--consumable--units",
        category: "consumable",
        netQuantity: 2,
        quality: 900,
      } as never),
    ]);

    expect(
      wrapper!
        .find('[data-test="transfer-line-lot-medpen--consumable--units--q900"]')
        .exists(),
    ).toBe(true);
  });

  it("leaves a single non-commodity grade unlabelled", async () => {
    await build([
      position({
        slug: "medpen--consumable--units",
        category: "consumable",
        quality: 0,
      } as never),
    ]);

    expect(wrapper!.find('[data-test^="transfer-line-lot-"]').exists()).toBe(
      false,
    );
  });

  it("moves part of one graded row out of that grade", async () => {
    const { onSend } = await build([
      position({ netQuantity: 0.606, quality: 786 } as never),
    ]);

    await wrapper!
      .find('[data-test="input-quantity-pos-1-q786"]')
      .setValue("0.5");
    await wrapper!.find('[data-test="transfer-submit"]').trigger("click");
    await flushPromises();

    expect(onSend).toHaveBeenCalledWith(
      expect.objectContaining({
        lines: [{ positionId: "pos-1", quantity: 0.5, quality: 786 }],
      }),
    );
  });

  it("sends a crafted lot with its recipe and grades", async () => {
    const { onSend } = await build([
      position({
        netQuantity: 2,
        crafted: {
          blueprint: { id: "bp-1", name: "Bulwark", slug: "bulwark" },
          qualities: { "1": 900 },
        },
      } as never),
    ]);

    await wrapper!.find('[data-test="transfer-submit"]').trigger("click");
    await flushPromises();

    expect(onSend).toHaveBeenCalledWith(
      expect.objectContaining({
        lines: [
          {
            positionId: "pos-1",
            quantity: 2,
            quality: null,
            craftedBlueprintId: "bp-1",
            craftedQualities: { "1": 900 },
          },
        ],
      }),
    );
  });

  it("offers a reset only once the amount has moved off the maximum", async () => {
    await build([position()]);

    expect(
      wrapper!
        .find('[data-test="transfer-reset-titanium--commodity--scu"]')
        .exists(),
    ).toBe(false);

    await wrapper!.find('[data-test="input-quantity-pos-1"]').setValue("10");

    const reset = wrapper!.find(
      '[data-test="transfer-reset-titanium--commodity--scu"]',
    );

    expect(reset.exists()).toBe(true);

    await reset.trigger("click");

    expect(
      (
        wrapper!.find('[data-test="input-quantity-pos-1"]')
          .element as HTMLInputElement
      ).value,
    ).toBe("96");
  });

  // Trimming a bulk selection is removing a line; a single line has nothing to
  // trim down to, so it carries no remove.
  it("removes a line only when several are in play", async () => {
    const { onSend } = await build([
      position(),
      position({
        id: "pos-2",
        slug: "medpen--consumable--units",
        name: "Medpen",
        netQuantity: 5,
      }),
    ]);

    await wrapper!
      .find('[data-test="transfer-remove-medpen--consumable--units"]')
      .trigger("click");

    expect(
      wrapper!
        .find('[data-test="transfer-remove-titanium--commodity--scu"]')
        .exists(),
    ).toBe(false);

    await wrapper!.find('[data-test="transfer-submit"]').trigger("click");
    await flushPromises();

    expect(onSend).toHaveBeenCalledWith(
      expect.objectContaining({
        lines: [{ positionId: "pos-1", quantity: 96 }],
      }),
    );
  });

  // All-or-nothing, the same rule the API applies.
  it("refuses to send when a line asks for more than the position holds", async () => {
    const { onSend } = await build([position()]);

    await wrapper!.find('[data-test="input-quantity-pos-1"]').setValue("500");

    expect(
      wrapper!
        .find('[data-test="transfer-over-stock-titanium--commodity--scu"]')
        .exists(),
    ).toBe(true);
    expect(
      wrapper!.find('[data-test="transfer-submit"]').attributes("disabled"),
    ).toBeDefined();

    // Past the disabled button: Enter in a field submits the form all the same.
    await wrapper!.find("#transfer-form").trigger("submit");
    await flushPromises();

    expect(onSend).not.toHaveBeenCalled();
  });

  it("says so when the far end has to answer", async () => {
    await build([position()], [pendingTarget]);

    expect(wrapper!.find('[data-test="transfer-hint"]').exists()).toBe(true);
  });

  it("says nothing extra when the move happens on the spot", async () => {
    await build([position()], [immediateTarget]);

    expect(wrapper!.find('[data-test="transfer-hint"]').exists()).toBe(false);
  });

  // An option that disappears when its list comes back empty is unreadable:
  // "no fleet can receive this" and "there is no such thing" look the same.
  it("offers the fleet kind even when no fleet can receive", async () => {
    const { wrapper: w } = await build([position()], [immediateTarget]);

    expect(w.find('[data-test="transfer-target-kind"]').exists()).toBe(true);

    (w.vm as unknown as { targetKind?: string }).targetKind = "fleet";
    await w.vm.$nextTick();

    expect(w.find('[data-test="transfer-no-targets"]').exists()).toBe(true);
    expect(
      w.find('[data-test="transfer-submit"]').attributes("disabled"),
    ).toBeDefined();
  });

  it("offers a kind picker once there are both", async () => {
    await build([position()], [immediateTarget, pendingTarget]);

    expect(wrapper!.find('[data-test="transfer-target-kind"]').exists()).toBe(
      true,
    );
  });

  // `mine` is a split rather than a kind: separating the reader's own
  // inventories out only means something when the source belongs to a fleet.
  it("splits off the reader's own inventories only for a fleet", async () => {
    const kinds = (w: ReturnType<typeof mount>) =>
      (w.vm as unknown as { availableKinds: string[] }).availableKinds;

    const asPerson = await build([position()]);
    expect(kinds(asPerson.wrapper)).not.toContain("mine");
    asPerson.wrapper.unmount();

    const asFleet = await build(
      [position()],
      [immediateTarget],
      vi.fn(),
      [],
      true,
    );
    expect(kinds(asFleet.wrapper)).toContain("mine");
  });

  // The member search names the fleet in its path, so asking with no group
  // chosen requests the members of "".
  it("asks for nobody's members when there is no group to pick from", async () => {
    const { wrapper: w } = await build([position()], [], vi.fn(), []);

    (w.vm as unknown as { targetKind?: string }).targetKind = "user";
    await w.vm.$nextTick();
    await flushPromises();

    expect(w.find('[data-test="transfer-target"]').exists()).toBe(false);
    expect(w.find('[data-test="transfer-no-targets"]').exists()).toBe(true);
    expect(fleetMembers).not.toHaveBeenCalled();
  });

  // People are reached through a fleet, so the kind is offered whenever the
  // reader is in one -- there is no flat list of people that could be empty.
  // The person list lives in the select, so nothing in `targetOptions` reacts
  // to a fleet change: a stale username would send the goods to the wrong
  // person entirely.
  it("clears the chosen person when the fleet they were picked from changes", async () => {
    const { wrapper: w } = await build([position()], [], vi.fn(), [
      { value: "crew", label: "Crew" },
      { value: "other", label: "Other" },
    ]);

    const target = w.findComponent({
      name: "BaseSelect",
      props: { name: "target" },
    });

    await w.vm.$nextTick();
    (w.vm as unknown as { targetValue?: string }).targetValue = "user:alice";
    await w.vm.$nextTick();

    (w.vm as unknown as { memberFleet?: string }).memberFleet = "other";
    await w.vm.$nextTick();

    expect(
      (w.vm as unknown as { targetValue?: string }).targetValue,
    ).toBeUndefined();
    expect(target).toBeDefined();
  });

  it("offers the person kind on fleet membership alone", async () => {
    await build([position()], [immediateTarget], vi.fn(), [
      { value: "crew", label: "Crew" },
    ]);

    expect(wrapper!.find('[data-test="transfer-target-kind"]').exists()).toBe(
      true,
    );
  });
});

// `Contracts::Progress` counts what a transfer naming the contract delivered,
// not what landed in the inventory -- so a delivery that cannot name one never
// moves the bar, however exactly it matches the line.
describe("TransferModal from a fleet inventory with holders", () => {
  const alice = { id: "alice", username: "alice" };
  const held = () => [
    position({
      netQuantity: 96,
      holders: [
        { holder: alice, netQuantity: 70 },
        { holder: null, netQuantity: 26 },
      ],
    }),
  ];

  const sourceHolderPicker = () =>
    wrapper!
      .findAllComponents({ name: "BaseSelect" })
      .find(
        (component) =>
          component.attributes("data-test") === "transfer-source-holder",
      );

  it("ships from the largest share by default, up to what it holds", async () => {
    const { onSend } = await build(held());

    await wrapper!.find('[data-test="transfer-submit"]').trigger("click");
    await flushPromises();

    expect(onSend).toHaveBeenCalledWith(
      expect.objectContaining({
        sourceHolderId: "alice",
        lines: [{ positionId: "pos-1", quantity: 70 }],
      }),
    );
  });

  it("ships the unassigned share as a null holder", async () => {
    const { onSend } = await build(held());

    await sourceHolderPicker()?.vm.$emit("update:modelValue", "unassigned");
    await flushPromises();
    await wrapper!.find('[data-test="transfer-submit"]').trigger("click");
    await flushPromises();

    expect(onSend).toHaveBeenCalledWith(
      expect.objectContaining({
        sourceHolderId: null,
        lines: [{ positionId: "pos-1", quantity: 26 }],
      }),
    );
  });

  it("keeps a chosen row the holder carries none of, at zero", async () => {
    await build([
      ...held(),
      position({
        id: "pos-2",
        slug: "medpen--consumable--units",
        name: "Medpen",
        unit: "units",
        netQuantity: 4,
        holders: [{ holder: { id: "bob", username: "bob" }, netQuantity: 4 }],
      }),
    ]);

    const line = wrapper!.find(
      '[data-test="transfer-line-medpen--consumable--units"]',
    );

    expect(line.exists()).toBe(true);
    expect(line.find(".transfer-line-max").text()).toBe("/ 0");
  });

  it("sends the other lines and leaves out the one at zero", async () => {
    const { onSend } = await build([
      ...held(),
      position({
        id: "pos-2",
        slug: "medpen--consumable--units",
        name: "Medpen",
        unit: "units",
        netQuantity: 4,
        holders: [{ holder: { id: "bob", username: "bob" }, netQuantity: 4 }],
      }),
    ]);

    await wrapper!.find('[data-test="transfer-submit"]').trigger("click");
    await flushPromises();

    expect(onSend).toHaveBeenCalledTimes(1);
    expect(
      onSend.mock.calls[0][0].lines.map(
        (line: { positionId: string }) => line.positionId,
      ),
    ).toEqual(["pos-1"]);
  });

  it("asks nothing about holders for stock that has none", async () => {
    const { onSend } = await build([position()]);

    expect(sourceHolderPicker()).toBeUndefined();

    await wrapper!.find('[data-test="transfer-submit"]').trigger("click");
    await flushPromises();

    expect(onSend.mock.calls[0][0]).not.toHaveProperty("sourceHolderId");
  });
});

describe("TransferModal towards a contract", () => {
  afterEach(() => {
    openContracts.value = [];
  });

  it("does not ask about contracts when the fleet has none running", async () => {
    const { wrapper } = await build([position()], [pendingTarget]);

    expect(wrapper.find("[data-test='transfer-contract']").exists()).toBe(
      false,
    );
  });

  it("sends the chosen contract with the transfer", async () => {
    openContracts.value = [{ id: "contract-1", title: "Craft 10 rifles" }];

    const { wrapper, onSend } = await build([position()], [pendingTarget]);

    const picker = wrapper
      .findAllComponents({ name: "BaseSelect" })
      .find(
        (component) =>
          component.attributes("data-test") === "transfer-contract",
      );

    expect(picker).toBeDefined();

    await picker?.vm.$emit("update:modelValue", "contract-1");
    await wrapper.find("[data-test='transfer-submit']").trigger("click");
    await flushPromises();

    expect(onSend).toHaveBeenCalledWith(
      expect.objectContaining({ contractId: "contract-1" }),
    );
  });

  it("leaves it out when no contract was picked", async () => {
    openContracts.value = [{ id: "contract-1", title: "Craft 10 rifles" }];

    const { wrapper, onSend } = await build([position()], [pendingTarget]);

    await wrapper.find("[data-test='transfer-submit']").trigger("click");
    await flushPromises();

    expect(onSend).toHaveBeenCalledWith(
      expect.objectContaining({ contractId: undefined }),
    );
  });

  const contractTarget: TransferTargetOption = {
    kind: "contract",
    value: "contract:c-1",
    label: "Buy titanium (Crew): Locker",
    needsAnswer: true,
    payload: { inventoryId: "locker", contractId: "c-1" },
  };

  it("offers the contract kind only when there is a contract to deliver to", async () => {
    const kinds = (w: ReturnType<typeof mount>) =>
      (w.vm as unknown as { availableKinds: string[] }).availableKinds;

    const without = await build([position()], [immediateTarget]);
    expect(kinds(without.wrapper)).not.toContain("contract");
    without.wrapper.unmount();

    const withContract = await build([position()], [contractTarget]);
    expect(kinds(withContract.wrapper)).toContain("contract");
  });

  // The author working their own contract picks the inventory itself; without
  // the contract offered there the delivery would count towards nothing.
  it("offers the contract an own inventory is the destination of", async () => {
    const locker: TransferTargetOption = {
      kind: "inventory",
      value: "inventoryId:locker",
      label: "Locker",
      needsAnswer: false,
      payload: { inventoryId: "locker" },
    };

    const { wrapper, onSend } = await build(
      [position()],
      [locker, { ...contractTarget, needsAnswer: false }],
    );

    const picker = wrapper
      .findAllComponents({ name: "BaseSelect" })
      .find(
        (component) =>
          component.attributes("data-test") === "transfer-contract",
      );

    expect(picker).toBeDefined();

    await picker?.vm.$emit("update:modelValue", "c-1");
    await wrapper.find("[data-test='transfer-submit']").trigger("click");
    await flushPromises();

    expect(onSend).toHaveBeenCalledWith(
      expect.objectContaining({ inventoryId: "locker", contractId: "c-1" }),
    );
  });

  // The target names its contract, so the separate picker has nothing to add
  // and must not override it.
  it("sends a contract target under its own contract", async () => {
    openContracts.value = [{ id: "other", title: "Something else" }];

    const { wrapper, onSend } = await build([position()], [contractTarget]);

    expect(wrapper.find("[data-test='transfer-contract']").exists()).toBe(
      false,
    );

    await wrapper.find("[data-test='transfer-submit']").trigger("click");
    await flushPromises();

    expect(onSend).toHaveBeenCalledWith(
      expect.objectContaining({ inventoryId: "locker", contractId: "c-1" }),
    );
  });
});
