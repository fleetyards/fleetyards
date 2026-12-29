import type { Model } from "@/services/fyApi";
import { fabricatorFigure } from "@/frontend/utils/fabricator";
import { medicalBedsFigure } from "@/frontend/utils/medicalBeds";

type Translate = (key: string, params?: Record<string, string>) => string;

export interface OnBoardFigure {
  key: string;
  label: string;
  value: string | number;
  unit?: string;
  hint?: string;
}

// What a ship carries for its crew beyond the figures every ship has.
export const onBoardFigures = (
  { metrics }: Pick<Model, "metrics">,
  t: Translate,
): OnBoardFigure[] => {
  const list: OnBoardFigure[] = [];

  const medicalBeds = medicalBedsFigure(metrics, t);

  if (medicalBeds) {
    list.push({
      key: "medical-beds",
      label: t("model.medicalBeds"),
      value: medicalBeds.value,
      unit: medicalBeds.viaModule,
    });
  }

  const fabricator = fabricatorFigure(metrics.fabricator, t);

  if (fabricator) {
    list.push({
      key: "fabricator",
      label: t("model.fabricator"),
      ...fabricator,
    });
  }

  if (metrics.ejectionSeats) {
    list.push({
      key: "ejection-seats",
      label: t("model.ejectionSeats"),
      value: metrics.ejectionSeats,
    });
  }

  return list;
};
