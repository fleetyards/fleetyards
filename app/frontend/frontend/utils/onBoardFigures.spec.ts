import type { ModelMetrics, WeaponRack } from "@/services/fyApi";
import { onBoardFigures } from "./onBoardFigures";

const t = (key: string) => key;

const keys = (metrics: Partial<ModelMetrics>, weaponRacks: WeaponRack[] = []) =>
  onBoardFigures({ metrics: metrics as ModelMetrics, weaponRacks }, t).map(
    ({ key }) => key,
  );

describe("onBoardFigures", () => {
  it("lists what the ship carries", () => {
    expect(
      keys(
        {
          ejectionSeats: 2,
          fabricator: { name: "RediMake" },
          medicalBeds: {
            tiers: [{ tier: 2, name: "Clinic", beds: 1 }],
            respawnBeds: 1,
          },
          suitLockers: 7,
        },
        [
          {
            key: "rack",
            count: 1,
            slots: [{ minSize: 1, maxSize: 1, types: [] }],
          },
        ],
      ),
    ).toEqual([
      "medical-beds",
      "fabricator",
      "ejection-seats",
      "weapon-racks",
      "suit-lockers",
    ]);
  });

  it("is empty for a ship that carries nothing", () => {
    expect(keys({})).toEqual([]);
  });
});
