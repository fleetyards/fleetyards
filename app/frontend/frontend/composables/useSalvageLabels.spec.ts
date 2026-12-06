import { beforeEach, describe, expect, it } from "vitest";
import { createPinia, setActivePinia } from "pinia";
import { useSalvageLabels } from "./useSalvageLabels";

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
});
