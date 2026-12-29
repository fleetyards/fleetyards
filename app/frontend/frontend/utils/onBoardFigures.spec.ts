import type { ModelMetrics } from "@/services/fyApi";
import { onBoardFigures } from "./onBoardFigures";

const t = (key: string) => key;

const keys = (metrics: Partial<ModelMetrics>) =>
  onBoardFigures({ metrics: metrics as ModelMetrics }, t).map(({ key }) => key);

describe("onBoardFigures", () => {
  it("lists what the ship carries", () => {
    expect(
      keys({
        ejectionSeats: 2,
        fabricator: { name: "RediMake" },
        medicalBeds: {
          tiers: [{ tier: 2, name: "Clinic", beds: 1 }],
          respawnBeds: 1,
        },
      }),
    ).toEqual(["medical-beds", "fabricator", "ejection-seats"]);
  });

  it("is empty for a ship that carries nothing", () => {
    expect(keys({})).toEqual([]);
  });
});
