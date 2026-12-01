import {
  FleetTaskForceVehicleReadinessEnum,
  FleetTaskForceVehicleStatusEnum,
  type FleetTaskForce,
  type LocationLink,
} from "@/services/fyApi";

export interface Theater {
  // The system's id, or `null` for the Task Forces stationed nowhere yet.
  key: string | null;
  system: LocationLink | null;
  taskForces: FleetTaskForce[];
}

/*
 * Task Forces by the system they are stationed in, in the fleet's own order:
 * a system comes where its first Task Force does, so arranging the Task Forces
 * arranges the theaters too. Those without a home come last.
 */
export const theatersFor = (taskForces: FleetTaskForce[]): Theater[] => {
  const theaters = new Map<string, Theater>();
  const unstationed: Theater = { key: null, system: null, taskForces: [] };

  taskForces.forEach((taskForce) => {
    const system = taskForce.homeSystem;

    if (!system) {
      unstationed.taskForces.push(taskForce);
      return;
    }

    const theater = theaters.get(system.id) ?? {
      key: system.id,
      system,
      taskForces: [],
    };
    theater.taskForces.push(taskForce);
    theaters.set(system.id, theater);
  });

  return [
    ...theaters.values(),
    ...(unstationed.taskForces.length ? [unstationed] : []),
  ];
};

const systemCode = (system: LocationLink | null | undefined) =>
  (system?.name ?? "")
    .normalize("NFKD")
    .replace(/[^A-Za-z]/g, "")
    .slice(0, 3)
    .toUpperCase() || "FLT";

/*
 * A call sign for the card, from the system and the Task Force's place in it:
 * TF-NYX-01. Shown, never stored, so it follows the order the officers set.
 */
export const designationFor = (
  system: LocationLink | null | undefined,
  index: number,
) => `TF-${systemCode(system)}-${String(index + 1).padStart(2, "0")}`;

// The short mark in a card's emblem: N1 for the first Task Force in Nyx.
export const emblemFor = (
  system: LocationLink | null | undefined,
  index: number,
) => `${systemCode(system).charAt(0)}${index + 1}`;

export interface TaskForceCounts {
  stationed: number;
  ready: number;
  reserve: number;
  drydock: number;
  awaiting: number;
}

// Stationed counts every ship an owner has said yes to, whatever its state;
// ready, reserve and drydock split it.
export const countsFor = (taskForces: FleetTaskForce[]): TaskForceCounts =>
  taskForces.reduce(
    (counts, taskForce) => {
      taskForce.vehicles.forEach((entry) => {
        if (entry.status !== FleetTaskForceVehicleStatusEnum.accepted) {
          counts.awaiting += 1;
          return;
        }

        counts.stationed += 1;
        if (entry.readiness === FleetTaskForceVehicleReadinessEnum.reserve) {
          counts.reserve += 1;
        } else if (
          entry.readiness === FleetTaskForceVehicleReadinessEnum.drydock
        ) {
          counts.drydock += 1;
        } else {
          counts.ready += 1;
        }
      });

      return counts;
    },
    { stationed: 0, ready: 0, reserve: 0, drydock: 0, awaiting: 0 },
  );
