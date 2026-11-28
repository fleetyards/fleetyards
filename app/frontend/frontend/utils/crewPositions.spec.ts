import type { ModelPosition } from "@/services/fyApi";
import { crewPositionIcon, groupCrewPositions } from "./crewPositions";

const position = (positionType: string, name: string) =>
  ({ positionType, name }) as ModelPosition;

describe("groupCrewPositions", () => {
  it("counts positions of one kind and name together", () => {
    const groups = groupCrewPositions([
      position("copilot", "Copilot"),
      position("pilot", "Pilot"),
      position("copilot", "Copilot"),
    ]);

    expect(
      groups.map(({ position: { name }, count }) => [name, count]),
    ).toEqual([
      ["Copilot", 2],
      ["Pilot", 1],
    ]);
  });
});

describe("crewPositionIcon", () => {
  it("falls back to a person for a kind it does not know", () => {
    expect(crewPositionIcon("cook")).toBe("fa-duotone fa-user");
  });
});
