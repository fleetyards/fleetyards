// What it takes to crack a rock. A rock cracks when
//
//   P x (1 - r x R) >= mass x decayPerMass
//
// where P is the head's fracture power times each module's power change, r
// the rock's resistance off the scanner and R the head's resistance factor:
// 1 + its modifier, times each module's. Power changes multiply -- the HUD's
// 148 % for a Helix II with +25, +25 and -5 is 1.25 x 1.25 x 0.95 -- and
// resistance changes are taken to multiply the same way. Checked against
// five cracks in game; the curve factor, the Easy/Medium/Hard bands and heads
// stacking on one rock are not part of it.

export type MiningPart = {
  fracturePower?: number | null;
  resistanceModifier?: number | null;
};

export type MiningHead = {
  fracturePower: number;
  resistanceModifier?: number | null;
};

export type SizedRock = {
  massMin?: number | null;
  massMax?: number | null;
};

export enum CrackVerdict {
  ALL = "all",
  SOME = "some",
  NONE = "none",
  UNKNOWN = "unknown",
}

const change = (percent?: number | null) => 1 + (percent ?? 0) / 100;

export const loadoutPower = (head: MiningHead, modules: MiningPart[] = []) =>
  modules.reduce(
    (power, part) => power * change(part.fracturePower),
    head.fracturePower,
  );

export const resistanceFactor = (
  head: MiningHead,
  modules: MiningPart[] = [],
) =>
  modules.reduce(
    (factor, part) => factor * change(part.resistanceModifier),
    change(head.resistanceModifier),
  );

// The heaviest rock, in tonnes, the loadout cracks at a resistance between 0
// and 1. A rock resisting more than the head can push through cracks at no
// mass at all.
export const maxMass = (
  power: number,
  factor: number,
  resistance: number,
  decayPerMass: number,
) => {
  if (decayPerMass <= 0) return 0;

  return Math.max(0, (power * (1 - resistance * factor)) / decayPerMass);
};

export const crackVerdict = (rock: SizedRock, reach?: number) => {
  if (reach == null || rock.massMin == null || rock.massMax == null) {
    return CrackVerdict.UNKNOWN;
  }
  if (reach >= rock.massMax) return CrackVerdict.ALL;
  if (reach >= rock.massMin) return CrackVerdict.SOME;

  return CrackVerdict.NONE;
};
