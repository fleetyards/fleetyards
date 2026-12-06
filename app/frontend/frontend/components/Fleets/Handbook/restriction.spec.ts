import {
  ALL_MEMBERS,
  restrictionLabel,
  restrictionParams,
  restrictionValue,
} from "@/frontend/components/Fleets/Handbook/restriction";

const t = (key: string, values?: Record<string, unknown>) =>
  `${key} ${JSON.stringify(values ?? {})}`;

const role = { id: "r1", name: "Officer" };
const award = { id: "a1", name: "Corporal", trackId: "t1", trackName: "Navy" };

describe("restriction", () => {
  it("names the role or the track step a page needs", () => {
    expect(
      restrictionLabel({ minFleetRole: role, minFleetAward: null }, t),
    ).toBe('fleetHandbook.restriction.role {"role":"Officer"}');
    expect(
      restrictionLabel({ minFleetRole: null, minFleetAward: award }, t),
    ).toBe('fleetHandbook.restriction.rank {"track":"Navy","rank":"Corporal"}');
    expect(
      restrictionLabel({ minFleetRole: null, minFleetAward: null }, t),
    ).toBeUndefined();
  });

  it("round-trips a restriction through the picker value", () => {
    expect(
      restrictionParams(
        restrictionValue({ minFleetRole: role, minFleetAward: null }),
      ),
    ).toEqual({ minFleetRoleId: "r1", minFleetAwardId: null });
    expect(
      restrictionParams(
        restrictionValue({ minFleetRole: null, minFleetAward: award }),
      ),
    ).toEqual({ minFleetRoleId: null, minFleetAwardId: "a1" });
    expect(restrictionValue()).toBe(ALL_MEMBERS);
    expect(restrictionParams(null)).toEqual({
      minFleetRoleId: null,
      minFleetAwardId: null,
    });
    expect(restrictionParams(ALL_MEMBERS)).toEqual({
      minFleetRoleId: null,
      minFleetAwardId: null,
    });
  });
});
