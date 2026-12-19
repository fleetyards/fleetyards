export interface BlueprintDimensions {
  length: number;
  beam: number;
  height: number;
}

// The band lays the views out side by side in a wide frame of fixed height. The
// stack puts each below the last, for a column that may grow as tall as it
// needs.
export type BlueprintVariant = "band" | "stack";

export type BlueprintViewKey = "top" | "side" | "front" | "rear";

// Columns side by side, each a stack of rows, each row views side by side. A
// stack lays its columns one under another instead.
export type BlueprintArrangement = BlueprintViewKey[][][];

export interface BlueprintFrame {
  variant: BlueprintVariant;
  width: number;
  // Only the band has a height to keep to.
  height?: number;
  // The views there are pictures for.
  views: BlueprintViewKey[];
}

export interface BlueprintViewSize {
  width: number;
  height: number;
}

export interface BlueprintLayout {
  pxPerMetre: number;
  arrangement: BlueprintArrangement;
  top: BlueprintViewSize;
  side: BlueprintViewSize;
  end: BlueprintViewSize;
}

// Room every view takes beside its drawing: the dimension line and its gap on
// one side, and the caption above.
export const DIMENSION_SPACE = 24;
export const CAPTION_SPACE = 22;
export const COLUMN_GAP = 64;
export const ROW_GAP = 24;
export const END_GAP = 32;

const MAX_PX_PER_METRE = 40;

// The first that draws the views largest wins: the side view over the end
// views suits a flat ship, one row a tall one, the top view over the side
// view a long one.
const BAND_ARRANGEMENTS: BlueprintArrangement[] = [
  [[["top"]], [["side"], ["front", "rear"]]],
  [[["top"]], [["side"]], [["front", "rear"]]],
  [[["top"], ["side"]], [["front", "rear"]]],
  [
    [["top"], ["side"]],
    [["front"], ["rear"]],
  ],
];

const STACK_ARRANGEMENT: BlueprintArrangement = [
  [["top"]],
  [["side"]],
  [["front", "rear"]],
];

// A length that grows with the scale, `metres * k + px`. A size is the largest
// of several, so that keeping it within a limit means keeping each of them.
type Term = [metres: number, px: number];
type Size = Term[];

const add = (a: Size, b: Size): Size =>
  a.flatMap(([am, ap]) => b.map(([bm, bp]): Term => [am + bm, ap + bp]));

const sum = (sizes: Size[], gap: number): Size =>
  sizes.reduce((total, size) => add(total, size), [
    [0, gap * (sizes.length - 1)],
  ] as Size);

const max = (sizes: Size[]): Size => sizes.flat();

// The largest scale at which every `metres * k + px <= limit` holds.
const largestScale = (size: Size, limit: number) =>
  Math.min(
    ...size
      .filter(([metres]) => metres > 0)
      .map(([metres, px]) => (limit - px) / metres),
  );

const drawnOnly = (
  arrangement: BlueprintArrangement,
  views: BlueprintViewKey[],
): BlueprintArrangement =>
  arrangement
    .map((column) =>
      column
        .map((row) => row.filter((key) => views.includes(key)))
        .filter((row) => row.length > 0),
    )
    .filter((column) => column.length > 0);

// One scale for every view, so a beam reads the same length on the top view as
// on the end views.
export const blueprintLayout = (
  { length, beam, height }: BlueprintDimensions,
  frame: BlueprintFrame,
): BlueprintLayout => {
  const metres: Record<BlueprintViewKey, [number, number]> = {
    top: [length, beam],
    side: [length, height],
    front: [beam, height],
    rear: [beam, height],
  };

  const viewWidth = (key: BlueprintViewKey): Size => [
    [metres[key][0], DIMENSION_SPACE],
  ];
  const viewHeight = (key: BlueprintViewKey): Size => [
    [metres[key][1], CAPTION_SPACE + DIMENSION_SPACE],
  ];

  const columnWidth = (column: BlueprintViewKey[][]) =>
    max(column.map((row) => sum(row.map(viewWidth), END_GAP)));
  const columnHeight = (column: BlueprintViewKey[][]) =>
    sum(
      column.map((row) => max(row.map(viewHeight))),
      ROW_GAP,
    );

  const scale = (arrangement: BlueprintArrangement) => {
    if (frame.variant === "stack") {
      return largestScale(max(arrangement.map(columnWidth)), frame.width);
    }

    return Math.min(
      largestScale(sum(arrangement.map(columnWidth), COLUMN_GAP), frame.width),
      largestScale(
        max(arrangement.map(columnHeight)),
        frame.height ?? Infinity,
      ),
    );
  };

  const candidates = (
    frame.variant === "band" ? BAND_ARRANGEMENTS : [STACK_ARRANGEMENT]
  ).map((arrangement) => drawnOnly(arrangement, frame.views));

  let best = { arrangement: candidates[0], k: -Infinity };

  candidates.forEach((arrangement) => {
    const k = scale(arrangement);

    // Within a hundredth of a pixel per metre, the earlier arrangement stays.
    if (k > best.k + 0.01) {
      best = { arrangement, k };
    }
  });

  const k = Math.max(0, Math.min(MAX_PX_PER_METRE, best.k));
  const pxPerMetre = Math.floor(k * 100) / 100;
  const px = (value: number) => Math.round(value * pxPerMetre);

  return {
    pxPerMetre,
    arrangement: best.arrangement,
    top: { width: px(length), height: px(beam) },
    side: { width: px(length), height: px(height) },
    end: { width: px(beam), height: px(height) },
  };
};

const SCALE_BAR_METRES = [10, 5, 2, 1];

// The longest round distance whose bar takes no more than half the drawing's
// width: ten metres of a small vehicle are wider than a phone.
export const scaleBarMetres = (pxPerMetre: number, width: number) =>
  SCALE_BAR_METRES.find((metres) => metres * pxPerMetre <= width / 2) ??
  SCALE_BAR_METRES[SCALE_BAR_METRES.length - 1];

// The band once it is wide enough to hold the top view beside the side view at
// a readable size; narrower frames stack.
export const BAND_MIN_WIDTH = 900;

export const blueprintVariant = (width: number): BlueprintVariant =>
  width >= BAND_MIN_WIDTH ? "band" : "stack";
