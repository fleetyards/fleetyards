import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { flushPromises } from "@vue/test-utils";
import { beforeEach, describe, expect, it, vi } from "vitest";
import Component from "./index.vue";

const api = vi.hoisted(() => ({
  flight: vi.fn(),
  taskForce: vi.fn(),
  fleetMembers: vi.fn(),
  squadronMembers: vi.fn(),
}));

vi.mock("@/services/fyApi", async (importOriginal) => {
  const { ref } = await import("vue");
  const mutation = (fn: (...args: unknown[]) => unknown) => () => ({
    mutateAsync: (...args: unknown[]) => Promise.resolve(fn(...args)),
    isPending: ref(false),
  });

  return {
    ...(await importOriginal<typeof import("@/services/fyApi")>()),
    useFleetMembers: (...args: unknown[]) => {
      api.fleetMembers(...args);
      return {
        data: ref({ items: [{ username: "kestrel_7" }, { username: "vex" }] }),
        isLoading: ref(false),
      };
    },
    useFleetSquadronMembers: (...args: unknown[]) => {
      api.squadronMembers(...args);
      return {
        data: ref({ items: [{ username: "wing_1" }] }),
        isLoading: ref(false),
      };
    },
    useUpdateFleetSquadronFlightSlotCandidates: mutation(api.flight),
    useUpdateFleetTaskForceSlotCandidates: mutation(api.taskForce),
  };
});

const mount = (scope: Record<string, string>) =>
  mountWithDefaults<typeof Component>(Component, {
    props: {
      slot: { id: "seat-1", title: "Turret", candidates: [] },
      scope: { fleetSlug: "fleet", teamId: "team-1", ...scope },
    },
  });

describe("FleetSquadronSlotCandidatesEditor", () => {
  beforeEach(() => {
    Object.values(api).forEach((fn) => fn.mockReset());
  });

  it("offers a Task Force seat to the fleet's members and saves it through the Task Force", async () => {
    const wrapper = await mount({ taskForceSlug: "nyx-picket" });

    expect(
      wrapper.find('[data-test="slot-candidate-option-wing_1"]').exists(),
    ).toBe(false);
    await wrapper
      .find('[data-test="slot-candidate-option-vex"]')
      .trigger("click");

    await (wrapper.vm as unknown as { submit: () => Promise<void> }).submit();
    await flushPromises();

    expect(api.taskForce).toHaveBeenCalledWith({
      fleetSlug: "fleet",
      fleetTaskForceSlug: "nyx-picket",
      id: "seat-1",
      data: { candidates: [{ username: "vex" }] },
    });
    expect(api.flight).not.toHaveBeenCalled();
  });

  it("offers a flight seat to the squadron's members", async () => {
    const wrapper = await mount({ squadronSlug: "alpha", flightId: "f-1" });

    expect(
      wrapper.find('[data-test="slot-candidate-option-wing_1"]').exists(),
    ).toBe(true);
    expect(
      wrapper.find('[data-test="slot-candidate-option-vex"]').exists(),
    ).toBe(false);
  });
});
