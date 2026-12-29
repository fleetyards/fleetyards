import { medicalBedsAfterSwap, medicalBedsFigure } from "./medicalBeds";

const NAMES: Record<number, string> = {
  1: "Hospital",
  2: "Clinic",
  3: "Ambulance",
};

const tiers = (beds: Record<number, number>) =>
  Object.entries(beds).map(([tier, count]) => ({
    tier: Number(tier),
    name: NAMES[Number(tier)],
    beds: count,
  }));

const t = (key: string, params?: Record<string, string>) =>
  params ? `${key}:${params.beds}` : key;

describe("medicalBedsFigure", () => {
  it("lists the ship's own beds by tier", () => {
    expect(
      medicalBedsFigure(
        { medicalBeds: { tiers: tiers({ 2: 1, 3: 4 }), respawnBeds: 5 } },
        t,
      ),
    ).toEqual({
      value: "1\u00a0×\u00a0T2, 4\u00a0×\u00a0T3",
      viaModule: undefined,
    });
  });

  it("adds the tiers a module brings more of, and not the ones it comes with", () => {
    expect(
      medicalBedsFigure(
        {
          medicalBeds: { tiers: tiers({ 3: 6 }), respawnBeds: 6 },
          moduleMedicalBeds: tiers({ 1: 2, 2: 4, 3: 6 }),
        },
        t,
      ),
    ).toEqual({
      value: "6\u00a0×\u00a0T3",
      viaModule:
        "model.medicalBedsViaModuleTiers:2\u00a0×\u00a0T1, 4\u00a0×\u00a0T2",
    });
  });

  it("shows the module's beds for a ship that has none itself", () => {
    expect(
      medicalBedsFigure({ moduleMedicalBeds: tiers({ 1: 2, 2: 3, 3: 3 }) }, t),
    ).toEqual({
      value: "2\u00a0×\u00a0T1, 3\u00a0×\u00a0T2, 3\u00a0×\u00a0T3",
      viaModule: "model.medicalBedsViaModule",
    });
  });

  it("names a tier the game has no rank for", () => {
    expect(
      medicalBedsFigure(
        {
          medicalBeds: {
            tiers: [{ tier: null, name: "Field", beds: 1 }],
            respawnBeds: 0,
          },
        },
        t,
      )?.value,
    ).toBe("1\u00a0×\u00a0Field");
  });

  it("is nothing for a ship without any", () => {
    expect(medicalBedsFigure({}, t)).toBeUndefined();
  });
});

describe("medicalBedsAfterSwap", () => {
  const beds = (counts: Record<number, number>) => ({
    tiers: tiers(counts),
    respawnBeds: Object.values(counts).reduce((sum, count) => sum + count, 0),
  });

  it("takes the replaced module's beds off before adding the fitted one's", () => {
    expect(
      medicalBedsAfterSwap(beds({ 3: 6 }), [beds({ 3: 3 })], [beds({ 1: 1 })]),
    ).toEqual(beds({ 1: 1, 3: 3 }));
  });

  it("is nothing once the last bed is taken out", () => {
    expect(
      medicalBedsAfterSwap(beds({ 3: 3 }), [beds({ 3: 3 })], [undefined]),
    ).toBeUndefined();
  });
});
