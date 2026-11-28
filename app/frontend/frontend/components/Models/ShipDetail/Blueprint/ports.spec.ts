import type { LoadoutSlot, ModelLoadoutPreviewPort } from "@/services/fyApi";
import { slotPositions } from "./ports";

const port = (
  name: string,
  position: number[],
  extra: Partial<ModelLoadoutPreviewPort> = {},
) =>
  ({
    name,
    parent: null,
    position,
    rotation: [0, 0, 0, 1],
    types: [],
    ...extra,
  }) as unknown as ModelLoadoutPreviewPort;

const slot = (name: string, slots: LoadoutSlot[] = []) =>
  ({
    name,
    hardpointId: name,
    types: [],
    editable: true,
    slots,
  }) as LoadoutSlot;

describe("slotPositions", () => {
  it("places a hull port where it is", () => {
    expect(
      slotPositions(
        [port("Hardpoint_Gun", [1, 2, -30])],
        [slot("hardpoint_gun")],
      ),
    ).toEqual({ hardpoint_gun: [1, 2, -30] });
  });

  it("carries a nested port through its parent's place and turn", () => {
    // A turret 10 up, turned half round on y: its gun 2 to its right sits 2 to
    // the hull's left.
    const positions = slotPositions(
      [
        port("turret", [0, 10, 0], { rotation: [0, 1, 0, 0] }),
        port("gun", [2, 0, 0], { parent: "turret" }),
      ],
      [slot("turret", [slot("gun")])],
    );

    expect(positions["turret/gun"][0]).toBeCloseTo(-2);
    expect(positions["turret/gun"][1]).toBeCloseTo(10);
  });

  it("leaves out ports the loadout has no slot for", () => {
    expect(slotPositions([port("door", [0, 0, 0])], [])).toEqual({});
  });
});
