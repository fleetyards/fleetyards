import { describe, expect, it } from "vitest";
import type { FittedSlot } from "@/frontend/composables/useComponentFitting";
import type {
  ModelExtended,
  ModelModule,
  VehicleLoadout,
} from "@/services/fyApi";
import { shipUnderLoadout } from "./useCompareShips";

const ship = {
  slug: "aegs-retaliator",
  speeds: { scmSpeed: 200, maxSpeed: 1000, pitch: 40, yaw: 30, roll: 90 },
  metrics: { cargo: 0, maxCargo: 74 },
  cargoHolds: [],
} as unknown as ModelExtended;

const loadout = (modules: string[]) =>
  ({
    items: modules.map((itemId, index) => ({
      slotPath: `slot_${index}`,
      itemType: "ModelModule",
      itemId,
    })),
  }) as unknown as VehicleLoadout;

const modules = [
  { id: "cargo", metrics: { cargo: 37 }, cargoHolds: [{ name: "hold" }] },
  { id: "living", metrics: {} },
] as unknown as ModelModule[];

const blade = (id: string, stock: string) =>
  [
    {
      path: "blade",
      slot: { category: "controller", stock: { id: stock } },
      content: {
        id,
        typeData: { scmSpeed: 230, angularVelocity: { pitch: 50 } },
      },
      children: [],
    },
  ] as unknown as FittedSlot[];

describe("shipUnderLoadout", () => {
  it("carries what the fitted modules carry, not the most the ship could", () => {
    const fitted = shipUnderLoadout(ship, loadout(["living"]), [], modules);

    expect(fitted.metrics.cargo).toBe(0);
    expect(fitted.metrics.maxCargo).toBe(0);
  });

  it("counts a module fitted to two slots twice", () => {
    const fitted = shipUnderLoadout(
      ship,
      loadout(["cargo", "cargo"]),
      [],
      modules,
    );

    expect(fitted.metrics.cargo).toBe(74);
    expect(fitted.cargoHolds).toHaveLength(2);
  });

  it("flies at the speeds of a swapped flight blade", () => {
    const fitted = shipUnderLoadout(ship, loadout([]), blade("b", "a"), []);

    expect(fitted.speeds).toMatchObject({
      scmSpeed: 230,
      maxSpeed: 1000,
      pitch: 50,
      yaw: 30,
    });
  });

  it("keeps the ship's own speeds under the stock blade", () => {
    const fitted = shipUnderLoadout(ship, loadout([]), blade("a", "a"), []);

    expect(fitted.speeds).toEqual(ship.speeds);
  });

  describe("medical beds", () => {
    const beds = (tier: number, name: string, count: number) => ({
      medicalBeds: {
        tiers: [{ tier, name, beds: count }],
        respawnBeds: count,
      },
    });

    // Delivered with a tier 3 module on either side.
    const apollo = {
      ...ship,
      metrics: {
        ...beds(3, "Ambulance", 6),
        moduleMedicalBeds: [{ tier: 1, name: "Hospital", beds: 2 }],
      },
    } as unknown as ModelExtended;

    const rooms = [0, 1].flatMap((index) => [
      {
        id: `stock-${index}`,
        slot: `slot_${index}`,
        stock: true,
        metrics: beds(3, "Ambulance", 3),
      },
      {
        id: `hospital-${index}`,
        slot: `slot_${index}`,
        stock: false,
        metrics: beds(1, "Hospital", 1),
      },
    ]) as unknown as ModelModule[];

    const under = (ids: string[]) =>
      shipUnderLoadout(apollo, loadout(ids), [], rooms).metrics;

    it("swaps the beds of the module it replaces", () => {
      expect(under(["hospital-0", "stock-1"]).medicalBeds).toEqual({
        tiers: [
          { tier: 1, name: "Hospital", beds: 1 },
          { tier: 3, name: "Ambulance", beds: 3 },
        ],
        respawnBeds: 4,
      });
    });

    it("keeps the beds of a slot the loadout does not name", () => {
      expect(under([]).medicalBeds).toEqual(apollo.metrics.medicalBeds);
    });

    it("no longer offers what other modules could bring", () => {
      expect(under(["hospital-0"]).moduleMedicalBeds).toBeUndefined();
    });
  });
});
