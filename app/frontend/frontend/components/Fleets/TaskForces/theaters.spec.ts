import { describe, expect, it } from "vitest";
import {
  FleetTaskForceVehicleReadinessEnum,
  FleetTaskForceVehicleStatusEnum,
  LocationKindEnum,
  type FleetTaskForce,
  type FleetTaskForceVehicle,
  type LocationLink,
} from "@/services/fyApi";
import { countsFor, designationFor, emblemFor, theatersFor } from "./theaters";

const system = (id: string, name: string): LocationLink => ({
  id,
  name,
  slug: name.toLowerCase(),
  kind: LocationKindEnum.SYSTEM,
  parentName: null,
});

const entry = (
  status: FleetTaskForceVehicle["status"],
  readiness: FleetTaskForceVehicle["readiness"] = FleetTaskForceVehicleReadinessEnum.ready,
): FleetTaskForceVehicle => ({
  id: `${status}-${Math.random()}`,
  status,
  readiness,
  vehicle: { id: "vehicle", name: null, model: {} },
  owner: { id: "owner", username: "owner" },
  createdAt: "2026-12-01T00:00:00Z",
  updatedAt: "2026-12-01T00:00:00Z",
});

const taskForce = (
  name: string,
  homeSystem: LocationLink | null,
  vehicles: FleetTaskForceVehicle[] = [],
): FleetTaskForce => ({
  id: name,
  name,
  slug: name.toLowerCase(),
  homeSystem,
  vehicles,
  createdAt: "2026-12-01T00:00:00Z",
  updatedAt: "2026-12-01T00:00:00Z",
});

const nyx = system("nyx", "Nyx");
const stanton = system("stanton", "Stanton");

describe("theatersFor", () => {
  it("groups Task Forces by system in the order their first one comes", () => {
    const theaters = theatersFor([
      taskForce("Levski", nyx),
      taskForce("Crusader", stanton),
      taskForce("Glaciem", nyx),
    ]);

    expect(theaters.map((theater) => theater.system?.name)).toEqual([
      "Nyx",
      "Stanton",
    ]);
    expect(theaters[0].taskForces.map((tf) => tf.name)).toEqual([
      "Levski",
      "Glaciem",
    ]);
  });

  it("puts the Task Forces stationed nowhere last", () => {
    const theaters = theatersFor([
      taskForce("Roaming", null),
      taskForce("Levski", nyx),
    ]);

    expect(theaters.map((theater) => theater.key)).toEqual(["nyx", null]);
  });

  it("has no theater for nowhere when every Task Force is stationed", () => {
    expect(theatersFor([taskForce("Levski", nyx)])).toHaveLength(1);
  });
});

describe("designations", () => {
  it("names a Task Force by its system and place", () => {
    expect(designationFor(nyx, 0)).toBe("TF-NYX-01");
    expect(designationFor(stanton, 11)).toBe("TF-STA-12");
    expect(emblemFor(nyx, 0)).toBe("N1");
  });

  it("falls back for a Task Force stationed nowhere", () => {
    expect(designationFor(null, 0)).toBe("TF-FLT-01");
  });
});

describe("countsFor", () => {
  it("counts stationed ships by readiness, apart from those awaiting their owner", () => {
    const counts = countsFor([
      taskForce("Levski", nyx, [
        entry(FleetTaskForceVehicleStatusEnum.accepted),
        entry(FleetTaskForceVehicleStatusEnum.requested),
        entry(
          FleetTaskForceVehicleStatusEnum.accepted,
          FleetTaskForceVehicleReadinessEnum.drydock,
        ),
      ]),
      taskForce("Crusader", stanton, [
        entry(
          FleetTaskForceVehicleStatusEnum.accepted,
          FleetTaskForceVehicleReadinessEnum.reserve,
        ),
      ]),
    ]);

    expect(counts).toEqual({
      stationed: 3,
      ready: 1,
      reserve: 1,
      drydock: 1,
      awaiting: 1,
    });
  });
});
