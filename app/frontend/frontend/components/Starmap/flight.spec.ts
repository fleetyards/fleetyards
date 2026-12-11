import { describe, expect, it } from "vitest";
import { flightAt, pulseAt } from "./flight";

describe("flightAt", () => {
  it("spools up at the start of a jump before it moves", () => {
    const frame = flightAt(0.5, 2);

    expect(frame).toMatchObject({ leg: 0, along: 0, streak: 0 });
    expect(frame?.spool).toBeGreaterThan(0);
  });

  it("streaks halfway through a jump", () => {
    const frame = flightAt(1.2, 2);

    expect(frame).toMatchObject({ leg: 0, spool: 0 });
    expect(frame?.along).toBeCloseTo(0.5);
    expect(frame?.streak).toBeCloseTo(1);
  });

  it("reaches the end of a jump before the next one starts", () => {
    expect(flightAt(1.9, 2)).toMatchObject({ leg: 0, along: 1 });
    expect(flightAt(2, 2)).toMatchObject({ leg: 1, along: 0 });
  });

  it("holds the flown route, then is over", () => {
    expect(flightAt(4.5, 2)?.leg).toBe(2);
    expect(flightAt(6, 2)).toBeNull();
  });

  it("flies a route of many jumps no longer than a capped time", () => {
    expect(flightAt(14.1, 40)?.leg).toBe(40);
  });

  it("flies nothing without a jump", () => {
    expect(flightAt(0, 0)).toBeNull();
  });
});

describe("pulseAt", () => {
  it("spreads the pulses over the jump and wraps them round", () => {
    expect(pulseAt(0, 1, 4)).toBe(0.25);
    expect(pulseAt(3.2, 1, 4)).toBeCloseTo(0.25);
    expect(pulseAt(0.8, 0, 4)).toBeGreaterThan(pulseAt(0.4, 0, 4));
  });
});
