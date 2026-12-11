import { describe, expect, it, vi } from "vitest";
import { type Commodity } from "@/services/fyApi";
import { i18nHelpers } from "@/shared/utils/I18nHelpers";
import { I18n } from "i18n-js";

vi.mock("@/shared/composables/useI18n", () => {
  const i18n = new I18n({
    en: { number: { format: { separator: ",", delimiter: "." } } },
  });

  return {
    useI18n: () => ({
      ...i18nHelpers(i18n),
      t: (key: string) => key,
      tExists: () => false,
    }),
  };
});

import { useCommodityStats } from "./useCommodityStats";

const statOf = (attributes: Partial<Commodity>, label: string) =>
  useCommodityStats(attributes as Commodity).value.find(
    (stat) => stat.label === label,
  )?.value;

describe("useCommodityStats", () => {
  it("states container sizes below one SCU in full", () => {
    expect(
      statOf(
        { containerSizes: [0.00035, 0.01, 0.125, 1, 32] },
        "labels.commodity.containerSizes",
      ),
    ).toBe("0,00035 · 0,01 · 0,125 · 1 · 32");
  });

  it.each([
    [0.000001, "0,000001"],
    [0.0012, "0,0012"],
  ])("states a piece of %s SCU in full", (pieceVolume, stated) => {
    expect(statOf({ pieceVolume }, "labels.commodity.pieceVolume")).toBe(
      stated,
    );
  });
});
