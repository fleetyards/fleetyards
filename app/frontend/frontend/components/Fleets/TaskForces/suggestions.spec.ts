import { describe, expect, it } from "vitest";
import { fieldableCount, suggestTaskForces } from "./suggestions";
import {
  FleetTaskForceVehicleReadinessEnum,
  FleetTaskForceVehicleStatusEnum,
  type FleetTaskForce,
  type FleetTaskForceVehicle,
} from "@/services/fyApi";

const nyx = { id: "nyx", name: "Nyx", slug: "nyx", kind: "system" };
const stanton = {
  id: "stanton",
  name: "Stanton",
  slug: "stanton",
  kind: "system",
};

const taskForce = (
  id: string,
  homeSystem: typeof nyx | null,
  vehicles: Partial<FleetTaskForceVehicle>[] = [],
) =>
  ({
    id,
    name: id,
    slug: id,
    homeSystem,
    vehicles,
    createdAt: "2026-12-01T00:00:00Z",
    updatedAt: "2026-12-01T00:00:00Z",
  }) as unknown as FleetTaskForce;

describe("suggestTaskForces", () => {
  const list = [
    taskForce("stanton-1", stanton),
    taskForce("nyx-1", nyx),
    taskForce("nowhere", null),
    taskForce("nyx-2", nyx),
  ];

  it("offers those stationed in the op's system first, in the fleet's order", () => {
    const { stationed, elsewhere } = suggestTaskForces(list, "nyx");

    expect(stationed.map((tf) => tf.id)).toEqual(["nyx-1", "nyx-2"]);
    expect(elsewhere.map((tf) => tf.id)).toEqual(["stanton-1", "nowhere"]);
  });

  it("suggests nothing for an op that names no system", () => {
    const { stationed, elsewhere } = suggestTaskForces(list, null);

    expect(stationed).toEqual([]);
    expect(elsewhere).toHaveLength(4);
  });
});

describe("fieldableCount", () => {
  it("counts the stationed ships that are not in drydock", () => {
    const tf = taskForce("nyx-1", nyx, [
      {
        status: FleetTaskForceVehicleStatusEnum.accepted,
        readiness: FleetTaskForceVehicleReadinessEnum.ready,
      },
      {
        status: FleetTaskForceVehicleStatusEnum.accepted,
        readiness: FleetTaskForceVehicleReadinessEnum.reserve,
      },
      {
        status: FleetTaskForceVehicleStatusEnum.accepted,
        readiness: FleetTaskForceVehicleReadinessEnum.drydock,
      },
      {
        status: FleetTaskForceVehicleStatusEnum.requested,
        readiness: FleetTaskForceVehicleReadinessEnum.ready,
      },
    ]);

    expect(fieldableCount(tf)).toBe(2);
  });
});
