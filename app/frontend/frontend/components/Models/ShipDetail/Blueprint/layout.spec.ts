import {
  type BlueprintArrangement,
  type BlueprintLayout,
  type BlueprintViewKey,
  blueprintLayout,
  blueprintVariant,
  CAPTION_SPACE,
  COLUMN_GAP,
  DIMENSION_SPACE,
  END_GAP,
  ROW_GAP,
  scaleBarMetres,
} from "./layout";

const galaxy = { length: 119.8, beam: 62.5, height: 20.8 };
const railen = { length: 49.9, beam: 51.38, height: 67.18 };
const hullCExtended = { length: 126.39, beam: 49.66, height: 49.66 };

const ALL_VIEWS: BlueprintViewKey[] = ["top", "side", "front", "rear"];
const FRONT_ONLY: BlueprintViewKey[] = ["top", "side", "front"];

const band = { variant: "band" as const, width: 1516, height: 346 };

// The band's drawn size, measured from the pixels the layout hands out.
const bandSize = ({ arrangement, top, side, end }: BlueprintLayout) => {
  const sizes = { top, side, front: end, rear: end };
  const columns = arrangement.map((column: BlueprintArrangement[number]) =>
    column.map((row) => ({
      width:
        row.reduce(
          (total, key) => total + sizes[key].width + DIMENSION_SPACE,
          0,
        ) +
        END_GAP * (row.length - 1),
      height: Math.max(
        ...row.map(
          (key) => sizes[key].height + CAPTION_SPACE + DIMENSION_SPACE,
        ),
      ),
    })),
  );

  return {
    width:
      columns.reduce(
        (total, rows) => total + Math.max(...rows.map((row) => row.width)),
        0,
      ) +
      COLUMN_GAP * (columns.length - 1),
    height: Math.max(
      ...columns.map(
        (rows) =>
          rows.reduce((total, row) => total + row.height, 0) +
          ROW_GAP * (rows.length - 1),
      ),
    ),
  };
};

describe("blueprintLayout", () => {
  it("draws every view at the same scale", () => {
    const layout = blueprintLayout(galaxy, {
      variant: "band",
      width: 1571,
      height: 346,
      views: ALL_VIEWS,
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
      views: ALL_VIEWS,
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

  it("puts the side view over the end views of a flat ship", () => {
    expect(
      blueprintLayout(galaxy, { ...band, views: ALL_VIEWS }).arrangement,
    ).toEqual([[["top"]], [["side"], ["front", "rear"]]]);
  });

  it.each([
    ["a tall ship", railen],
    ["an extended Hull C", hullCExtended],
  ])("lays %s out in one row, larger than over its end views", (_, ship) => {
    const layout = blueprintLayout(ship, { ...band, views: ALL_VIEWS });
    const sideOverEnds =
      (band.height - 2 * (CAPTION_SPACE + DIMENSION_SPACE) - ROW_GAP) /
      (2 * ship.height);

    expect(layout.arrangement).toEqual([
      [["top"]],
      [["side"]],
      [["front", "rear"]],
    ]);
    expect(layout.pxPerMetre).toBeGreaterThan(1.5 * sideOverEnds);
  });

  it.each([
    ["galaxy", galaxy],
    ["railen", railen],
    ["hull c extended", hullCExtended],
    ["a long, thin ship", { length: 300, beam: 30, height: 20 }],
  ])("keeps %s within the band", (_, ship) => {
    const size = bandSize(blueprintLayout(ship, { ...band, views: ALL_VIEWS }));

    expect(size.width).toBeLessThanOrEqual(band.width);
    expect(size.height).toBeLessThanOrEqual(band.height);
  });

  it("leaves views without pictures out of the arrangement", () => {
    expect(
      blueprintLayout(galaxy, { ...band, views: ["top", "front"] }).arrangement,
    ).toEqual([[["top"]], [["front"]]]);
  });

  it("lets the band's height decide for a long, wide ship", () => {
    const layout = blueprintLayout(galaxy, {
      variant: "band",
      width: 3000,
      height: 346,
      views: ALL_VIEWS,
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
      views: ALL_VIEWS,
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
      views: ALL_VIEWS,
    });
    const frontOnly = blueprintLayout(galaxy, {
      variant: "stack",
      width: 330,
      views: FRONT_ONLY,
    });

    expect(frontOnly.pxPerMetre).toBeGreaterThan(withRear.pxPerMetre);
  });

  it("draws nothing for a ship without dimensions", () => {
    const layout = blueprintLayout(
      { length: 0, beam: 0, height: 0 },
      { variant: "stack", width: 330, views: FRONT_ONLY },
    );

    expect(layout.top).toEqual({ width: 0, height: 0 });
  });
});

describe("scaleBarMetres", () => {
  it("marks ten metres where they fit", () => {
    expect(scaleBarMetres(14.9, 310)).toBe(10);
    expect(scaleBarMetres(40, 1571)).toBe(10);
  });

  it("marks a shorter distance for a small vehicle on a phone", () => {
    expect(scaleBarMetres(40, 688)).toBe(5);
    expect(scaleBarMetres(40, 310)).toBe(2);
    expect(scaleBarMetres(40, 100)).toBe(1);
  });
});

describe("blueprintVariant", () => {
  it("stacks a narrow frame and bands a wide one", () => {
    expect(blueprintVariant(780)).toBe("stack");
    expect(blueprintVariant(1571)).toBe("band");
  });
});
