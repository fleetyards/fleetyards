import {
  FleetTaskForceVehicleReadinessEnum,
  FleetTaskForceVehicleStatusEnum,
  type FleetTaskForce,
} from "@/services/fyApi";

export interface TaskForceSuggestion {
  stationed: FleetTaskForce[];
  elsewhere: FleetTaskForce[];
}

// An op in a system is offered the Task Forces already stationed there first;
// the rest follow in the fleet's own order, since an officer may still move
// one in for it.
export const suggestTaskForces = (
  taskForces: FleetTaskForce[],
  systemId?: string | null,
): TaskForceSuggestion => {
  if (!systemId) return { stationed: [], elsewhere: [...taskForces] };

  return {
    stationed: taskForces.filter((tf) => tf.homeSystem?.id === systemId),
    elsewhere: taskForces.filter((tf) => tf.homeSystem?.id !== systemId),
  };
};

// Ships a team built from the Task Force would field: stationed, and not in
// drydock.
export const fieldableCount = (taskForce: FleetTaskForce) =>
  taskForce.vehicles.filter(
    (entry) =>
      entry.status === FleetTaskForceVehicleStatusEnum.accepted &&
      entry.readiness !== FleetTaskForceVehicleReadinessEnum.drydock,
  ).length;
