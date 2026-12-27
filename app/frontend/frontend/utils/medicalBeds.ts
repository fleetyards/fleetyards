import type { MedicalBedTier, ModelMetrics } from "@/services/fyApi";

type Translate = (key: string, params?: Record<string, string>) => string;

export interface MedicalBedsFigure {
  value: string;
  viaModule?: string;
}

// A count never wraps away from its tier.
const tierList = (tiers: MedicalBedTier[]) =>
  tiers
    .map(
      ({ tier, name, beds }) =>
        `${beds}\u00a0×\u00a0${tier ? `T${tier}` : name}`,
    )
    .join(", ");

// A ship's medical beds as delivered, and the tiers its modules bring more of.
// A ship that only has them with a module shows those.
export const medicalBedsFigure = (
  metrics: Pick<ModelMetrics, "medicalBeds" | "moduleMedicalBeds">,
  t: Translate,
): MedicalBedsFigure | undefined => {
  const own = metrics.medicalBeds?.tiers ?? [];
  const viaModule = (metrics.moduleMedicalBeds ?? []).filter(
    (tier) =>
      tier.beds > (own.find(({ name }) => name === tier.name)?.beds ?? 0),
  );

  if (!own.length) {
    return viaModule.length
      ? {
          value: tierList(viaModule),
          viaModule: t("model.medicalBedsViaModule"),
        }
      : undefined;
  }

  return {
    value: tierList(own),
    viaModule: viaModule.length
      ? t("model.medicalBedsViaModuleTiers", { beds: tierList(viaModule) })
      : undefined,
  };
};
