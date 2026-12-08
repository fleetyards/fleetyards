import { describe, expect, it } from "vitest";
import { createPinia, setActivePinia } from "pinia";
import { useOreFigures } from "./useOreFigures";

describe("useOreFigures", () => {
  setActivePinia(createPinia());

  it("states zero as a figure rather than as not available", () => {
    const { number, percent } = useOreFigures();

    expect(number(0)).toBe("0");
    expect(percent(0)).toMatch(/^0\s?%$/);
  });

  it("reads a fraction as a percentage", () => {
    const { percent } = useOreFigures();

    expect(percent(-0.4)).toMatch(/^-40\s?%$/);
  });

  it("keeps a hand gem's few thousandths of an SCU and rounds a ship rock's tonnes", () => {
    const { scuRange, massRange } = useOreFigures();

    expect(scuRange(0.0019, 0.0062)).toBe("0,0019–0,0062 SCU");
    expect(massRange(272.0913, 66542.8905)).toBe("272–66\u202F543 t");
  });

  it("states a rock that comes in one size once", () => {
    const { scuRange } = useOreFigures();

    expect(scuRange(0.0253, 0.0253)).toBe("0,0253 SCU");
  });

  it("answers nothing for a rock the export has no size for", () => {
    const { scuRange } = useOreFigures();

    expect(scuRange(null, 4)).toBeUndefined();
  });

  it("answers nothing for a figure the build does not state", () => {
    const { number, percent } = useOreFigures();

    expect(number(null)).toBeUndefined();
    expect(percent(undefined)).toBeUndefined();
  });
});
