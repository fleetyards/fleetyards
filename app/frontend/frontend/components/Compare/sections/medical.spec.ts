import { describe, expect, it, vi } from "vitest";
import type { CompareShip } from "@/frontend/components/Compare/types";
import { useMedicalSection } from "./medical";

vi.mock("@/shared/composables/useI18n", () => ({
  useI18n: () => ({
    t: (key: string, params?: Record<string, unknown>) =>
      params ? `${key}:${Object.values(params).join()}` : key,
  }),
}));

const ship = (key: string, metrics: Partial<CompareShip["metrics"]> = {}) =>
  ({ key, name: key, metrics }) as unknown as CompareShip;

const apollo = ship("apollo", {
  medicalBeds: {
    tiers: [{ tier: 3, name: "Ambulance", beds: 6 }],
    respawnBeds: 6,
  },
  moduleMedicalBeds: [
    { tier: 1, name: "Hospital", beds: 2 },
    { tier: 3, name: "Ambulance", beds: 6 },
  ],
});

const carrack = ship("carrack", {
  medicalBeds: {
    tiers: [
      { tier: 2, name: "Clinic", beds: 1 },
      { tier: 3, name: "Ambulance", beds: 2 },
    ],
    respawnBeds: 3,
  },
});

const rowsOf = (ships: CompareShip[]) =>
  useMedicalSection(ships).medical.value?.rows.map((row) => [
    row.label,
    ...row.cells.map((cell) => ("value" in cell ? cell.value : undefined)),
  ]);

describe("useMedicalSection", () => {
  it("lists the beds by tier, best first, and what modules add", () => {
    expect(rowsOf([apollo, carrack])).toEqual([
      ["labels.model.medicalBedsTier:2", undefined, "1"],
      ["labels.model.medicalBedsTier:3", "6", "2"],
      ["labels.model.respawnBeds", "6", "3"],
      ["labels.compare.medicalBedsViaModule", "2\u00a0×\u00a0T1", undefined],
    ]);
  });

  it("shows a ship that only has beds with a module", () => {
    const galaxy = ship("galaxy", {
      moduleMedicalBeds: [{ tier: 1, name: "Hospital", beds: 2 }],
    });

    expect(rowsOf([galaxy])).toEqual([
      ["labels.compare.medicalBedsViaModule", "2\u00a0×\u00a0T1"],
    ]);
  });

  it("is left out when no compared ship has any", () => {
    expect(rowsOf([ship("gladius"), ship("arrow")])).toBeUndefined();
  });
});
