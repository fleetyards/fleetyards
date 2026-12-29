import { FabricatorBonusCategoryEnum } from "@/services/fyApi";
import { fabricatorFigure } from "./fabricator";

const t = (key: string, params?: Record<string, string>) =>
  params?.percent ? `${key}:${params.percent}` : key;

describe("fabricatorFigure", () => {
  it("says what it crafts faster and reads the multiplier as by how much", () => {
    expect(
      fabricatorFigure(
        {
          name: "RediMake",
          bonus: {
            category: FabricatorBonusCategoryEnum.ARMOR,
            timeMultiplier: 0.7,
          },
        },
        t,
      ),
    ).toEqual({
      value: "model.fabricatorBonus.armor",
      unit: "model.fabricatorFaster:30",
      hint: "RediMake: model.fabricatorBonusHint.armor:30",
    });
  });

  it("names a fabricator that crafts nothing faster", () => {
    expect(fabricatorFigure({ name: "RediMake" }, t)).toEqual({
      value: "RediMake",
    });
  });

  it("is nothing for a ship without one", () => {
    expect(fabricatorFigure(undefined, t)).toBeUndefined();
  });
});
