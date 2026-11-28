import type { ModelPosition } from "@/services/fyApi";

export const crewPositionIcon = (positionType: string) => {
  switch (positionType) {
    case "pilot":
      return "fa-duotone fa-plane";
    case "copilot":
      return "fa-duotone fa-plane-up";
    case "turret_gunner":
      return "fa-duotone fa-crosshairs";
    case "engineer":
      return "fa-duotone fa-wrench";
    case "gunner":
      return "fa-duotone fa-gun";
    case "loadmaster":
      return "fa-duotone fa-boxes-stacked";
    case "passenger":
      return "fa-duotone fa-person-seat-reclined";
    case "operator":
      return "fa-duotone fa-desktop";
    default:
      return "fa-duotone fa-user";
  }
};

// Positions of the same kind and name once each, with how many there are.
export const groupCrewPositions = (positions: ModelPosition[] = []) => {
  const groups: Record<string, { position: ModelPosition; count: number }> = {};

  positions.forEach((position) => {
    const key = `${position.positionType}-${position.name}`;
    if (groups[key]) {
      groups[key].count += 1;
    } else {
      groups[key] = { position, count: 1 };
    }
  });

  return Object.values(groups);
};
