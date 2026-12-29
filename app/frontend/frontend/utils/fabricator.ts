import type { ModelFabricator } from "@/services/fyApi";

type Translate = (key: string, params?: Record<string, string>) => string;

export interface FabricatorFigure {
  value: string;
  unit?: string;
  hint?: string;
}

// What a ship's fabricator crafts faster and by how much, or its name where it
// crafts nothing faster.
export const fabricatorFigure = (
  fabricator: ModelFabricator | undefined,
  t: Translate,
): FabricatorFigure | undefined => {
  if (!fabricator) return undefined;

  const { name, bonus } = fabricator;

  if (!bonus) return { value: name };

  const percent = String(Math.round((1 - bonus.timeMultiplier) * 100));

  return {
    value: t(`model.fabricatorBonus.${bonus.category}`),
    unit: t("model.fabricatorFaster", { percent }),
    hint: `${name}: ${t(`model.fabricatorBonusHint.${bonus.category}`, { percent })}`,
  };
};
