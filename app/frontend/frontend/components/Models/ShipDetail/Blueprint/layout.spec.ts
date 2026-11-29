import {
  blueprintLayout,
  blueprintVariant,
  CAPTION_SPACE,
  COLUMN_GAP,
  DIMENSION_SPACE,
  END_GAP,
  ROW_GAP,
} from "./layout";

const galaxy = { length: 119.8, beam: 62.5, height: 20.8 };

describe("blueprintLayout", () => {
  it("draws every view at the same scale", () => {
    const layout = blueprintLayout(galaxy, {
      variant: "band",
      width: 1571,
      height: 346,
      rear: true,
    });

    expect(layout.top.height).toBe(layout.end.width);
    expect(layout.top.width).toBe(layout.side.width);
    expect(layout.side.height).toBe(layout.end.height);
    expect(layout.top.width / layout.top.height).toBeCloseTo(
      galaxy.length / galaxy.beam,
      1,
    );
  });

  it("keeps a band within its width and height", () => {
    const frame = {
      variant: "band" as const,
      width: 1571,
      height: 346,
      rear: true,
    };
    const { top, side, end } = blueprintLayout(galaxy, frame);

    const rightColumn = Math.max(
      side.width + DIMENSION_SPACE,
      2 * (end.width + DIMENSION_SPACE) + END_GAP,
    );

    expect(
      top.width + DIMENSION_SPACE + COLUMN_GAP + rightColumn,
    ).toBeLessThanOrEqual(frame.width);
    expect(top.height + CAPTION_SPACE + DIMENSION_SPACE).toBeLessThanOrEqual(
      frame.height,
    );
    expect(
      2 * (side.height + CAPTION_SPACE + DIMENSION_SPACE) + ROW_GAP,
    ).toBeLessThanOrEqual(frame.height);
  });

  it("lets the band's height decide for a long, wide ship", () => {
    const layout = blueprintLayout(galaxy, {
      variant: "band",
      width: 3000,
      height: 346,
      rear: true,
    });

    expect(layout.pxPerMetre).toBe(
      Math.floor(
        ((346 - CAPTION_SPACE - DIMENSION_SPACE) / galaxy.beam) * 100,
      ) / 100,
    );
  });

  it("sizes a stack by its width alone", () => {
    const layout = blueprintLayout(galaxy, {
      variant: "stack",
      width: 330,
      rear: true,
    });

    expect(layout.top.width + DIMENSION_SPACE).toBeLessThanOrEqual(330);
    expect(
      2 * (layout.end.width + DIMENSION_SPACE) + END_GAP,
    ).toBeLessThanOrEqual(330);
  });

  it("gives a ship without rear views more room for its front", () => {
    const withRear = blueprintLayout(galaxy, {
      variant: "stack",
      width: 330,
      rear: true,
    });
    const frontOnly = blueprintLayout(galaxy, {
      variant: "stack",
      width: 330,
      rear: false,
    });

    expect(frontOnly.pxPerMetre).toBeGreaterThan(withRear.pxPerMetre);
  });

  it("draws nothing for a ship without dimensions", () => {
    const layout = blueprintLayout(
      { length: 0, beam: 0, height: 0 },
      { variant: "stack", width: 330, rear: false },
    );

    expect(layout.top).toEqual({ width: 0, height: 0 });
  });
});

describe("blueprintVariant", () => {
  it("stacks a narrow frame and bands a wide one", () => {
    expect(blueprintVariant(780)).toBe("stack");
    expect(blueprintVariant(1571)).toBe("band");
  });
});
