import { beforeEach, describe, expect, it } from "vitest";
import { createPinia, setActivePinia } from "pinia";
import { useSalvageLabels } from "./useSalvageLabels";
import { SalvageActionEnum } from "@/services/fyApi";

describe("useSalvageLabels", () => {
  beforeEach(() => {
    setActivePinia(createPinia());
  });

  const passTime = (seconds: number | null) =>
    useSalvageLabels().passTime(seconds);

  it("keeps a pass under a minute in seconds", () => {
    expect(passTime(43.7)).toBe("44 s");
  });

  it("writes a longer pass as minutes and padded seconds", () => {
    expect(passTime(65.2)).toBe("1:05 min");
  });

  it("has nothing to say about a hull out of reach", () => {
    expect(passTime(null)).toBeUndefined();
  });

  it("leaves out the fracture clause when nothing is fractured first", () => {
    expect(
      useSalvageLabels().reachSummary([
        { action: SalvageActionEnum.DISINTEGRATE },
        { action: SalvageActionEnum.OUT_OF_REACH },
      ]),
    ).toBe("Disintegrates 1 of 2 hulls whole.");
  });

  it("states the limits only when the arm has both fields", () => {
    const { reachLimits } = useSalvageLabels();

    expect(reachLimits(44.55, 40.5)).toMatch(
      /^Disintegration up to 44\D6 m radius, fracture up to 40\D5 m\.$/,
    );
    expect(reachLimits(44.55, null)).toBeUndefined();
  });
});
