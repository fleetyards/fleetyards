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

  return { number, percent };
};
