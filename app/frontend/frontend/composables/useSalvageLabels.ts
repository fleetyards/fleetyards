import { SalvageActionEnum } from "@/services/fyApi";
import { PillVariantsEnum } from "@/shared/components/base/Pill/types";
import { useI18n } from "@/shared/composables/useI18n";

export const useSalvageLabels = () => {
  const { t, toNumber } = useI18n();

  const actionLabel = (action: SalvageActionEnum) => {
    switch (action) {
      case SalvageActionEnum.DISINTEGRATE:
        return t("labels.salvageMetrics.actions.disintegrate");
      case SalvageActionEnum.FRACTURE:
        return t("labels.salvageMetrics.actions.fracture");
      default:
        return t("labels.salvageMetrics.actions.outOfReach");
    }
  };

  const actionVariant = (action: SalvageActionEnum) => {
    switch (action) {
      case SalvageActionEnum.DISINTEGRATE:
        return PillVariantsEnum.SUCCESS;
      case SalvageActionEnum.FRACTURE:
        return PillVariantsEnum.WARNING;
      default:
        return PillVariantsEnum.NEUTRAL;
    }
  };

  const passTime = (seconds?: number | null) => {
    if (seconds === undefined || seconds === null) return undefined;

    const rounded = Math.round(seconds);
    const minutes = Math.floor(rounded / 60);

    if (!minutes) {
      return t("labels.salvageMetrics.seconds", { seconds: rounded });
    }

    return t("labels.salvageMetrics.minutes", {
      minutes,
      seconds: String(rounded % 60).padStart(2, "0"),
    });
  };

  const radius = (value?: number | null) =>
    value === undefined || value === null ? undefined : `${toNumber(value)} m`;

  return { actionLabel, actionVariant, passTime, radius };
};
