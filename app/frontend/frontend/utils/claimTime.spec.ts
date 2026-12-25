import { describe, expect, it } from "vitest";
import { claimTimeKey } from "./claimTime";

describe("claimTimeKey", () => {
  it("splits decimal minutes into minutes and seconds", () => {
    expect(claimTimeKey(5.83).parts).toEqual({ minutes: "5", seconds: "50" });
    expect(claimTimeKey(18).parts).toEqual({ minutes: "18", seconds: "00" });
  });

  it("carries seconds that round up to a full minute", () => {
    expect(claimTimeKey(1.999).parts).toEqual({ minutes: "2", seconds: "00" });
  });

  it("switches to hours from sixty minutes on", () => {
    expect(claimTimeKey(253)).toEqual({
      key: "labels.insurance.timeWithHours",
      parts: { hours: "4", minutes: "13" },
    });
    expect(claimTimeKey(59.999).parts).toEqual({ hours: "1", minutes: "0" });
  });
});
