import type {
  MedicalBeds,
  MedicalBedTier,
  ModelMetrics,
} from "@/services/fyApi";

type Translate = (key: string, params?: Record<string, string>) => string;

export interface MedicalBedsFigure {
  value: string;
  viaModule?: string;
}

// A count never wraps away from its tier.
export function medicalBedTierList(tiers: MedicalBedTier[]): string {
  return tiers
    .map(
      ({ tier, name, beds }) =>
        `${beds}\u00a0×\u00a0${tier ? `T${tier}` : name}`,
    )
    .join(", ");
}

// Best tier first, one the game does not rank last.
export function compareMedicalBedTiers(
  a: MedicalBedTier,
  b: MedicalBedTier,
): number {
  return (a.tier ?? Infinity) === (b.tier ?? Infinity)
    ? a.name.localeCompare(b.name)
    : (a.tier ?? Infinity) - (b.tier ?? Infinity);
}

// The tiers a ship's modules bring more of than it is delivered with.
export function medicalBedTiersViaModule(
  metrics: Pick<ModelMetrics, "medicalBeds" | "moduleMedicalBeds">,
): MedicalBedTier[] {
  const own = metrics.medicalBeds?.tiers ?? [];

  return (metrics.moduleMedicalBeds ?? []).filter(
    (tier) =>
      tier.beds > (own.find(({ name }) => name === tier.name)?.beds ?? 0),
  );
}

// A ship's beds once modules are swapped. Its own count includes the modules it
// is delivered with, so the ones taken out have to come off it.
export function medicalBedsAfterSwap(
  own: MedicalBeds | undefined,
  removed: (MedicalBeds | undefined)[],
  added: (MedicalBeds | undefined)[],
): MedicalBeds | undefined {
  const tiers = new Map<string, MedicalBedTier>();
  let respawnBeds = 0;

  const count = (beds: MedicalBeds | undefined, sign: 1 | -1) => {
    beds?.tiers.forEach((tier) => {
      const total = (tiers.get(tier.name)?.beds ?? 0) + sign * tier.beds;
      tiers.set(tier.name, { ...tier, beds: total });
    });
    respawnBeds += sign * (beds?.respawnBeds ?? 0);
  };

  count(own, 1);
  removed.forEach((beds) => count(beds, -1));
  added.forEach((beds) => count(beds, 1));

  const left = [...tiers.values()]
    .filter(({ beds }) => beds > 0)
    .sort(compareMedicalBedTiers);

  return left.length || respawnBeds > 0
    ? { tiers: left, respawnBeds: Math.max(0, respawnBeds) }
    : undefined;
}

// A ship's medical beds as delivered, and the tiers its modules bring more of.
// A ship that only has them with a module shows those.
export const medicalBedsFigure = (
  metrics: Pick<ModelMetrics, "medicalBeds" | "moduleMedicalBeds">,
  t: Translate,
): MedicalBedsFigure | undefined => {
  const own = metrics.medicalBeds?.tiers ?? [];
  const viaModule = medicalBedTiersViaModule(metrics);

  if (!own.length) {
    return viaModule.length
      ? {
          value: medicalBedTierList(viaModule),
          viaModule: t("model.medicalBedsViaModule"),
        }
      : undefined;
  }

  return {
    value: medicalBedTierList(own),
    viaModule: viaModule.length
      ? t("model.medicalBedsViaModuleTiers", {
          beds: medicalBedTierList(viaModule),
        })
      : undefined,
  };
};
