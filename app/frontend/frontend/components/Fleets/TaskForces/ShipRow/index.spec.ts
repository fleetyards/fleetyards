import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { beforeEach, describe, expect, it, vi } from "vitest";
import Component from "./index.vue";
import {
  FleetTaskForceVehicleReadinessEnum,
  FleetTaskForceVehicleStatusEnum,
  type FleetTaskForceVehicle,
} from "@/services/fyApi";

// The ship's picture is lazy, and jsdom has no IntersectionObserver for it.
beforeEach(() => {
  vi.stubGlobal(
    "IntersectionObserver",
    class {
      observe() {}
      unobserve() {}
      disconnect() {}
    },
  );
});

const entry = (
  overrides: Partial<FleetTaskForceVehicle> = {},
): FleetTaskForceVehicle => ({
  id: "entry-1",
  status: FleetTaskForceVehicleStatusEnum.accepted,
  readiness: FleetTaskForceVehicleReadinessEnum.ready,
  vehicle: { id: "vehicle-1", name: "Vigilant", model: { name: "Idris-P" } },
  owner: { id: "user-1", username: "kestrel_7" },
  createdAt: "2026-12-01T00:00:00Z",
  updatedAt: "2026-12-01T00:00:00Z",
  ...overrides,
});

const mount = (value: FleetTaskForceVehicle) =>
  mountWithDefaults<typeof Component>(Component, { props: { entry: value } });

describe("FleetTaskForceShipRow", () => {
  it("names the ship and its owner, and says it is stationed", async () => {
    const wrapper = await mount(entry());

    expect(wrapper.text()).toContain("Vigilant");
    expect(wrapper.text()).toContain("Idris-P");
    expect(wrapper.text()).toContain("kestrel_7");
    expect(wrapper.classes()).not.toContain("task-force-ship--requested");
  });

  it("falls back to the model where the owner keeps the name to themselves", async () => {
    const wrapper = await mount(
      entry({ vehicle: { id: "v", name: null, model: { name: "Idris-P" } } }),
    );

    expect(wrapper.find(".task-force-ship__name").text()).toBe("Idris-P");
  });

  it("shows a stationed ship's readiness, and greys a ship in drydock", async () => {
    const wrapper = await mount(
      entry({ readiness: FleetTaskForceVehicleReadinessEnum.drydock }),
    );

    expect(wrapper.classes()).toContain("task-force-ship--drydock");
    expect(
      wrapper.find('[data-test="task-force-ship-status"]').classes(),
    ).toContain("task-force-ship__status--drydock");
  });

  it("marks a ship still waiting for its owner", async () => {
    const wrapper = await mount(
      entry({ status: FleetTaskForceVehicleStatusEnum.requested }),
    );

    expect(wrapper.classes()).toContain("task-force-ship--requested");
    expect(
      wrapper.find('[data-test="task-force-ship-status"]').classes(),
    ).toContain("task-force-ship__status--requested");
  });
});
