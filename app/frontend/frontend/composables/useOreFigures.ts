import { useI18n } from "@/shared/composables/useI18n";

// An ore's figures are fractions the game states outright, and zero is one of
// them: aluminium has no instability. `toNumber` reads zero as "not available",
// so it is formatted here instead.
export const useOreFigures = () => {
  const { t, toNumber } = useI18n();

  const number = (value?: number | null) => {
    if (value == null) return undefined;

    return value === 0 ? "0" : String(toNumber(value));
  };

  const percent = (fraction?: number | null) => {
    if (fraction == null) return undefined;

    return fraction === 0
      ? t("number.percent", { count: 0 })
      : String(toNumber(fraction * 100, "percent"));
  };

  // Rocks run from a hand gem of a few thousandths of an SCU to a ship rock
  // of tens of thousands of tonnes, so a fixed number of decimals would show
  // the one as 0 or the other as noise. Three significant digits, and whole
  // numbers from a hundred up. Separators as `toNumber` writes them, so the
  // figures on one page agree.
  const amount = (value: number) => {
    const plain = new Intl.NumberFormat(
      "en-US",
      Math.abs(value) >= 100
        ? { maximumFractionDigits: 0 }
        : { maximumSignificantDigits: 3 },
    ).format(value);

    const separator = t("number.format.separator") || ",";

    return plain.replace(/[,.]/g, (mark) =>
      mark === "," ? "\u202F" : separator,
    );
  };

  const range = (
    unit: "cargo" | "weight",
    min?: number | null,
    max?: number | null,
  ) => {
    if (min == null || max == null) return undefined;

    const count = min === max ? amount(min) : `${amount(min)}–${amount(max)}`;

    return `${count} ${t(`number.units.${unit}`)}`;
  };

  const scuRange = (min?: number | null, max?: number | null) =>
    range("cargo", min, max);

  const massRange = (min?: number | null, max?: number | null) =>
    range("weight", min, max);

  const mass = (value: number) =>
    `${amount(value)} ${t("number.units.weight")}`;

  return { number, percent, amount, mass, scuRange, massRange };
};
