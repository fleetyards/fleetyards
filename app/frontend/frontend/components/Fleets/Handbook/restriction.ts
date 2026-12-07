import type { FleetHandbookPageRef } from "@/services/fyApi";

type Translate = (key: string, values?: Record<string, unknown>) => string;

export const restrictionLabel = (
  page: Pick<FleetHandbookPageRef, "minFleetRole" | "minFleetAward">,
  t: Translate,
): string | undefined => {
  if (page.minFleetRole) {
    return t("fleetHandbook.restriction.role", {
      role: page.minFleetRole.name,
    });
  }

  if (page.minFleetAward) {
    return t("fleetHandbook.restriction.rank", {
      track: page.minFleetAward.trackName,
      rank: page.minFleetAward.name,
    });
  }

  return undefined;
};

export const ALL_MEMBERS = "all";

export const restrictionValue = (
  page?: Pick<FleetHandbookPageRef, "minFleetRole" | "minFleetAward">,
): string => {
  if (page?.minFleetRole) return `role:${page.minFleetRole.id}`;
  if (page?.minFleetAward) return `award:${page.minFleetAward.id}`;

  return ALL_MEMBERS;
};

export const restrictionParams = (
  value: string | null | undefined,
): { minFleetRoleId: string | null; minFleetAwardId: string | null } => {
  const [kind, id] = (value ?? ALL_MEMBERS).split(":");

  return {
    minFleetRoleId: kind === "role" ? id : null,
    minFleetAwardId: kind === "award" ? id : null,
  };
};
