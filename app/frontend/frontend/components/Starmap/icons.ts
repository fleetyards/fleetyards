import { CanvasTexture, SRGBColorSpace, type Texture } from "three";
import { LocationKindEnum } from "@/services/fyApi";
import { GLYPHS } from "@/frontend/components/Locations/KindIcon/glyphs";

/**
 * Places on the map are drawn with the glyphs the location pages give their
 * kinds, inside a reticle: a ring on a recessed disc with four ticks outside
 * it, so a station reads as a station and an outpost as an outpost, and
 * what a reader travels to stands out from what is merely there.
 */
export interface StarmapMarker {
  // Across, in pixels, ticks included, whatever the distance.
  size: number;
  color: string;
  // A heavier ring: what a reader travels to.
  framed: boolean;
}

// Monochrome, as the rest of the app: a place reads by its glyph and its
// size, and colour is kept for selection and for the jump points that lead
// out of the system.
const MAJOR: StarmapMarker = { size: 40, color: "#eeeeee", framed: true };
const PLACE: StarmapMarker = { size: 34, color: "#c8c8c8", framed: false };

export const MARKERS: Partial<Record<LocationKindEnum, StarmapMarker>> = {
  [LocationKindEnum.STATION]: MAJOR,
  [LocationKindEnum.CITY]: MAJOR,
  [LocationKindEnum.SPACEPORT]: MAJOR,
  [LocationKindEnum.JUMP_POINT]: { size: 40, color: "#c39bd3", framed: true },
  [LocationKindEnum.OUTPOST]: PLACE,
  [LocationKindEnum.CLINIC]: PLACE,
  [LocationKindEnum.DISTRICT]: PLACE,
  [LocationKindEnum.POINT_OF_INTEREST]: PLACE,
  [LocationKindEnum.ASTEROID]: { size: 28, color: "#959595", framed: false },
  [LocationKindEnum.ANOMALY]: { size: 30, color: "#c39bd3", framed: false },
  [LocationKindEnum.NAV_POINT]: { size: 26, color: "#959595", framed: false },
};

const OTHER: StarmapMarker = { size: 28, color: "#959595", framed: false };

export const markerOf = (kind: LocationKindEnum) => MARKERS[kind] ?? OTHER;

// How a marker answers the reader: at rest, under the pointer, focused, or
// seen faintly round the far side of its body.
export const MARKER_STATES = ["rest", "hover", "selected", "ghost"] as const;
export type MarkerState = (typeof MARKER_STATES)[number];

// The reticle in a 100-unit box: the ring's radius, and where the ticks
// start and end outside it.
const RING = 36;
const TICK_FROM = 40;
const TICK_TO = 49;

// The share of a marker's size the ring covers, for what sits on its edge.
export const RING_SHARE = RING / 50;

const ACCENT = "#428bca";
const EDGE = "rgb(122 130 136 / 0.7)";
const ENDCAP = "#7a8288";
const LIFTED = "#eeeeee";
const FIELD = "rgb(18 20 23 / 0.88)";

// Drawn larger than shown, so the glyph stays sharp on a dense screen.
const PIXELS = 160;

const svgOf = (
  kind: LocationKindEnum,
  { color, framed }: StarmapMarker,
  state: MarkerState,
) => {
  const glyph = GLYPHS[kind] ?? GLYPHS[LocationKindEnum.OTHER];
  const scoped = (markup?: string) => markup?.replaceAll("{id}", "g") ?? "";
  const width = glyph.width ?? 512;

  const lit = state === "hover" || state === "selected";
  const ring =
    state === "selected" ? ACCENT : state === "hover" ? "#c8c8c8" : EDGE;
  const ticks = lit ? ACCENT : ENDCAP;
  const ink = lit ? LIFTED : color;
  const ringWidth = framed ? 4.5 : 2.5;
  const dash = state === "ghost" ? ` stroke-dasharray="6 5"` : "";

  // The glyph fills 56% of the ring, centred however wide it is drawn.
  const across = RING * 2 * 0.56;
  const scale = across / Math.max(width, 512);
  const glyphX = 50 - (width * scale) / 2;
  const glyphY = 50 - (512 * scale) / 2;

  const tick = (x1: number, y1: number, x2: number, y2: number) =>
    `<line x1="${x1}" y1="${y1}" x2="${x2}" y2="${y2}"/>`;

  return (
    `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" color="${ink}">` +
    `<circle cx="50" cy="50" r="${RING}" fill="${FIELD}" stroke="${ring}" stroke-width="${ringWidth}"${dash}/>` +
    `<g stroke="${ticks}" stroke-width="2.5">` +
    tick(50, 50 - TICK_TO, 50, 50 - TICK_FROM) +
    tick(50, 50 + TICK_FROM, 50, 50 + TICK_TO) +
    tick(50 - TICK_TO, 50, 50 - TICK_FROM, 50) +
    tick(50 + TICK_FROM, 50, 50 + TICK_TO, 50) +
    "</g>" +
    `<g transform="translate(${glyphX} ${glyphY}) scale(${scale})">` +
    `<defs>${scoped(glyph.defs)}</defs>` +
    `<g fill="${ink}" opacity="0.45">${scoped(glyph.secondary)}</g>` +
    `<g fill="${ink}">${scoped(glyph.primary)}</g>` +
    "</g>" +
    "</svg>"
  );
};

const cache = new Map<string, Texture>();

/**
 * A kind's marker in one state as a texture. Drawn once per kind and state,
 * and filled in as soon as the browser has read the SVG; until then it is
 * transparent.
 */
export const markerTexture = (
  kind: LocationKindEnum,
  state: MarkerState = "rest",
): Texture => {
  const marker = markerOf(kind);
  const key = `${kind}:${state}`;
  const known = cache.get(key);
  if (known) return known;

  const canvas = document.createElement("canvas");
  canvas.width = PIXELS;
  canvas.height = PIXELS;

  const texture = new CanvasTexture(canvas);
  texture.colorSpace = SRGBColorSpace;
  cache.set(key, texture);

  const image = new Image();
  image.onload = () => {
    canvas.getContext("2d")?.drawImage(image, 0, 0, PIXELS, PIXELS);
    texture.needsUpdate = true;
  };
  image.src = `data:image/svg+xml;charset=utf-8,${encodeURIComponent(svgOf(kind, marker, state))}`;

  return texture;
};

// The textures outlive any one scene: a few dozen of them at most.
export const disposeMarkers = () => {
  for (const texture of cache.values()) texture.dispose();
  cache.clear();
};
