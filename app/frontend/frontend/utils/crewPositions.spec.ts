import type { ModelPosition } from "@/services/fyApi";
import {
  crewPositionIcon,
  crewPositionsTooltip,
  groupCrewPositions,
} from "./crewPositions";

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

describe("crewPositionsTooltip", () => {
  it("lists each position with its icon and escapes its name", () => {
    expect(
      crewPositionsTooltip([
        position("pilot", "Pilot"),
        position("copilot", "<b>Copilot</b>"),
        position("copilot", "<b>Copilot</b>"),
      ]),
    ).toBe(
      '<i class="fa-duotone fa-plane"></i> Pilot<br>' +
        '<i class="fa-duotone fa-plane-up"></i> 2× &lt;b&gt;Copilot&lt;/b&gt;',
    );
  });
});
