export interface BlueprintDimensions {
  length: number;
  beam: number;
  height: number;
}

// The band lays the top view beside the side view with the end views under it,
// for a wide frame of fixed height. The stack puts each below the last, for a
// column that may grow as tall as it needs.
export type BlueprintVariant = "band" | "stack";

export interface BlueprintFrame {
  variant: BlueprintVariant;
  width: number;
  // Only the band has a height to keep to.
  height?: number;
  rear: boolean;
}

export interface BlueprintViewSize {
  width: number;
  height: number;
}

export interface BlueprintLayout {
  pxPerMetre: number;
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

// The largest scale at which every constraint `a * k + b <= c` holds.
const largestScale = (constraints: [a: number, b: number, c: number][]) =>
  Math.max(
    0,
    Math.min(
      MAX_PX_PER_METRE,
      ...constraints.filter(([a]) => a > 0).map(([a, b, c]) => (c - b) / a),
    ),
  );

// One scale for every view, so a beam reads the same length on the top view as
// on the end views.
export const blueprintLayout = (
  { length, beam, height }: BlueprintDimensions,
  frame: BlueprintFrame,
): BlueprintLayout => {
  const ends = frame.rear ? 2 : 1;
  const endsConstraint: [number, number, number] = [
    ends * beam,
    ends * DIMENSION_SPACE + (ends - 1) * END_GAP,
    frame.width,
  ];

  let k: number;

  if (frame.variant === "band") {
    const bandHeight = frame.height ?? Infinity;

    k = largestScale([
      // Top view and side view side by side.
      [2 * length, 2 * DIMENSION_SPACE + COLUMN_GAP, frame.width],
      // Top view beside the end views.
      [
        length + ends * beam,
        DIMENSION_SPACE +
          COLUMN_GAP +
          ends * DIMENSION_SPACE +
          (ends - 1) * END_GAP,
        frame.width,
      ],
      // The top view's height.
      [beam, CAPTION_SPACE + DIMENSION_SPACE, bandHeight],
      // The side view over the end views.
      [2 * height, 2 * (CAPTION_SPACE + DIMENSION_SPACE) + ROW_GAP, bandHeight],
    ]);
  } else {
    k = largestScale([[length, DIMENSION_SPACE, frame.width], endsConstraint]);
  }

  const pxPerMetre = Math.floor(k * 100) / 100;
  const px = (metres: number) => Math.round(metres * pxPerMetre);

  return {
    pxPerMetre,
    top: { width: px(length), height: px(beam) },
    side: { width: px(length), height: px(height) },
    end: { width: px(beam), height: px(height) },
  };
};

// The band once it is wide enough to hold the top view beside the side view at
// a readable size; narrower frames stack.
export const BAND_MIN_WIDTH = 1100;

export const blueprintVariant = (width: number): BlueprintVariant =>
  width >= BAND_MIN_WIDTH ? "band" : "stack";
