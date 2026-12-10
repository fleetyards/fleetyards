import { describe, expect, it } from "vitest";
import { countedLabel } from "./useCountUp";

describe("countedLabel", () => {
  it("counts the number and keeps the rest of the label", () => {
    expect(countedLabel("Length 119.8 m", 0.5)).toBe("Length 59.9 m");
    expect(countedLabel("Länge 62,50 m", 0.5)).toBe("Länge 31,25 m");
    expect(countedLabel("20 m", 0)).toBe("0 m");
  });

  it("counts a number past a thousand", () => {
    expect(countedLabel("1,000 m", 0.5)).toBe("500 m");
    expect(countedLabel("1,000.00 m", 0.5)).toBe("500.00 m");
    expect(countedLabel("1.000,50 m", 0.5)).toBe("500,25 m");
  });

  it("leaves a label without a number alone", () => {
    expect(countedLabel("—", 0.5)).toBe("—");
  });
});
