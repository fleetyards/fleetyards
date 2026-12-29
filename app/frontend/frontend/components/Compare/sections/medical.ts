import { computed, toValue, type MaybeRefOrGetter } from "vue";
import {
  hasRowData,
  valueRows,
  type CompareMetric,
  type CompareSection,
  type CompareShip,
} from "@/frontend/components/Compare/types";
import {
  compareMedicalBedTiers,
  medicalBedTierList,
  medicalBedTiersViaModule,
} from "@/frontend/utils/medicalBeds";
import { useI18n } from "@/shared/composables/useI18n";
import type { MedicalBedTier } from "@/services/fyApi";

export const useMedicalSection = (models: MaybeRefOrGetter<CompareShip[]>) => {
  const { t } = useI18n();

  const tiersOf = (model: CompareShip) =>
    model.metrics.medicalBeds?.tiers ?? [];

  const beds = (
    key: string,
    label: string,
    pick: (model: CompareShip) => number | undefined,
  ): CompareMetric<CompareShip> => ({
    key,
    label,
    direction: "higher",
    counts: {},
    raw: (model) => pick(model) || undefined,
    value: (model) => (pick(model) ? String(pick(model)) : undefined),
    visible: (list) => list.some((model) => !!pick(model)),
  });

  const tierLabel = ({ tier, name }: MedicalBedTier) =>
    tier
      ? t("labels.model.medicalBedsTier", { tier })
      : t("labels.model.medicalBedsNamed", { name });

  const medical = computed<CompareSection | undefined>(() => {
    const list = toValue(models);

    const tiers = [
      ...new Map(
        list.flatMap(tiersOf).map((tier) => [tier.name, tier]),
      ).values(),
    ].sort(compareMedicalBedTiers);

    const rows = valueRows<CompareShip>(
      [
        ...tiers.map((tier) =>
          beds(
            `medical-beds-${tier.name.toLowerCase()}`,
            tierLabel(tier),
            (model) =>
              tiersOf(model).find(({ name }) => name === tier.name)?.beds,
          ),
        ),
        beds(
          "medical-respawn-beds",
          t("labels.model.respawnBeds"),
          (model) => model.metrics.medicalBeds?.respawnBeds,
        ),
        {
          key: "medical-beds-via-module",
          label: t("labels.compare.medicalBedsViaModule"),
          value: (model) =>
            medicalBedTierList(medicalBedTiersViaModule(model.metrics)) ||
            undefined,
          visible: (all) =>
            all.some((model) => medicalBedTiersViaModule(model.metrics).length),
        },
      ],
      list.map((model) => ({ key: model.key, subject: model })),
    );

    return hasRowData(rows)
      ? { id: "medical", title: t("model.medicalBeds"), rows }
      : undefined;
  });

  return { medical };
};
