import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { beforeEach, describe, expect, it, vi } from "vitest";
import Component from "./index.vue";
import {
  FleetTaskForceVehicleReadinessEnum,
  FleetTaskForceVehicleStatusEnum,
  MissionSlottableTypeEnum,
  type FleetTaskForce,
  type MissionShip,
  type MissionSlot,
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

const seat = (id: string, title: string, role?: "pilot"): MissionSlot => ({
  id,
  slottableType: MissionSlottableTypeEnum.MISSION_SHIP,
  slottableId: "ship-1",
  title,
  position: role ? -1 : 1,
  derived: false,
  role,
  candidates: [],
});

const ship: MissionShip = {
  id: "ship-1",
  missionTeamId: "team-1",
  title: undefined,
  displayTitle: "Vigilant",
  position: 0,
  strict: true,
  model: { id: "model-1", name: "Idris-P", slug: "idris-p" } as never,
  vehicle: { id: "vehicle-1", name: "Vigilant", username: "kestrel_7" },
  allowedModels: [],
  slots: [seat("turret", "Turret"), seat("pilot", "Pilot", "pilot")],
};

const taskForce = (
  readiness: FleetTaskForceVehicleReadinessEnum,
  ships: MissionShip[] = [ship],
): FleetTaskForce => ({
  id: "tf-1",
  name: "Nyx Picket",
  slug: "nyx-picket",
  teamId: "team-1",
  ships,
  slots: [],
  vehicles: [
    {
      id: "entry-1",
      status: FleetTaskForceVehicleStatusEnum.accepted,
      readiness,
      vehicle: { id: "vehicle-1", name: "Vigilant" } as never,
      owner: { id: "user-1", username: "kestrel_7" },
      createdAt: "2026-12-01T00:00:00Z",
      updatedAt: "2026-12-01T00:00:00Z",
    },
  ],
  createdAt: "2026-12-01T00:00:00Z",
  updatedAt: "2026-12-01T00:00:00Z",
});

const mount = (value: FleetTaskForce) =>
  mountWithDefaults<typeof Component>(Component, {
    props: { fleetSlug: "fleet", taskForce: value },
  });

describe("FleetTaskForceLineup", () => {
  it("lists each ship with its owner and its seats, the open pilot seat first", async () => {
    const wrapper = await mount(
      taskForce(FleetTaskForceVehicleReadinessEnum.ready),
    );

    expect(wrapper.text()).toContain("Vigilant");
    expect(wrapper.text()).toContain("kestrel_7");

    const seats = wrapper.findAll('[data-test^="task-force-lineup-seat-"]');
    expect(seats.map((row) => row.attributes("data-test"))).toEqual([
      "task-force-lineup-seat-pilot",
      "task-force-lineup-seat-turret",
    ]);
    expect(seats[0].text()).toContain(
      "The owner is not seated here by default.",
    );
  });

  it("names who usually flies a seat", async () => {
    const crewed = {
      ...ship,
      slots: [
        {
          ...seat("turret", "Turret"),
          candidates: [
            { id: "c-1", position: 0, username: "vex", vehicle: null },
            { id: "c-2", position: 1, username: "kestrel_7", vehicle: null },
          ],
        },
      ],
    } as MissionShip;
    const wrapper = await mount(
      taskForce(FleetTaskForceVehicleReadinessEnum.ready, [crewed]),
    );

    expect(
      wrapper.find('[data-test="task-force-lineup-seat-turret"]').text(),
    ).toContain("Usually vex, then kestrel_7");
  });

  it("says a ship in drydock stays behind", async () => {
    const wrapper = await mount(
      taskForce(FleetTaskForceVehicleReadinessEnum.drydock),
    );

    expect(wrapper.text()).toContain("stays behind when fielded");
  });

  it("says ships join once stationed when there are none", async () => {
    const wrapper = await mount(
      taskForce(FleetTaskForceVehicleReadinessEnum.ready, []),
    );

    expect(wrapper.find('[data-test="task-force-lineup-empty"]').exists()).toBe(
      true,
    );
  });
});
