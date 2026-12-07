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

  it("answers nothing for a figure the build does not state", () => {
    const { number, percent } = useOreFigures();

    expect(number(null)).toBeUndefined();
    expect(percent(undefined)).toBeUndefined();
  });
});
