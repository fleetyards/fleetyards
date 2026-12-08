import { describe, expect, it } from "vitest";
import {
  CrackVerdict,
  crackVerdict,
  loadoutPower,
  maxMass,
  resistanceFactor,
} from "./crackRule";

const ARBOR_MH2 = { fracturePower: 2900, resistanceModifier: 25 };
const HELIX_II = { fracturePower: 4930, resistanceModifier: -30 };
const RIEGER_C3 = { fracturePower: 25 };
const FOCUS_III = { fracturePower: -5 };

describe("crackRule", () => {
  it("multiplies the modules' power changes", () => {
    const power = loadoutPower(HELIX_II, [RIEGER_C3, RIEGER_C3, FOCUS_III]);

    expect(power / HELIX_II.fracturePower).toBeCloseTo(1.484, 3);
  });

  it("reads the head's resistance modifier as a factor", () => {
    expect(resistanceFactor(ARBOR_MH2)).toBeCloseTo(1.25);
    expect(resistanceFactor(HELIX_II)).toBeCloseTo(0.7);
    expect(resistanceFactor({ fracturePower: 1 })).toBe(1);
  });

  // The cracks from the scans: the Arbor MH2 broke the 9,912 t rock at 21 %
  // and not the 11,925 t one at 23 %; the moduled Helix II broke neither the
  // 33,842 t rock at 44 % nor the 93,506 t one at 59 %.
  it("agrees with the cracks seen in game", () => {
    const arbor = (resistance: number) =>
      maxMass(ARBOR_MH2.fracturePower, 1.25, resistance, 0.2);
    const helix = (resistance: number) =>
      maxMass(
        loadoutPower(HELIX_II, [RIEGER_C3, RIEGER_C3, FOCUS_III]),
        resistanceFactor(HELIX_II),
        resistance,
        0.2,
      );

    expect(arbor(0)).toBeGreaterThan(1820);
    expect(arbor(0.21)).toBeGreaterThan(9912);
    expect(arbor(0.23)).toBeLessThan(11925);
    expect(helix(0.44)).toBeLessThan(33842);
    expect(helix(0.59)).toBeLessThan(93506);
  });

  it("cracks nothing past the resistance the head can push through", () => {
    expect(maxMass(2900, 1.25, 0.9, 0.2)).toBe(0);
  });

  it("tells whether every rock of a kind cracks, only the lighter ones, or none", () => {
    const rock = { massMin: 100, massMax: 1000 };

    expect(crackVerdict(rock, 1000)).toBe(CrackVerdict.ALL);
    expect(crackVerdict(rock, 500)).toBe(CrackVerdict.SOME);
    expect(crackVerdict(rock, 50)).toBe(CrackVerdict.NONE);
    expect(crackVerdict({ massMin: null, massMax: null }, 50)).toBe(
      CrackVerdict.UNKNOWN,
    );
    expect(crackVerdict(rock, undefined)).toBe(CrackVerdict.UNKNOWN);
  });
});
