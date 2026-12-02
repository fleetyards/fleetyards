export interface OrbitBody {
  id: string;
  name: string;
  // Metres in system space, the star at the origin; the orbital plane is x/y.
  position?: number[];
}

export interface OrbitMarker {
  bodyId: string | null;
}

export interface PlacedBody extends OrbitBody {
  x: number;
  y: number;
  orbitX: number;
  orbitY: number;
  marked: boolean;
  labelX: number;
  labelAnchor: "start" | "end";
}

export interface OrbitLayout {
  width: number;
  height: number;
  centerX: number;
  centerY: number;
  starMarked: boolean;
  bodies: PlacedBody[];
}

const WIDTH = 320;
const HEIGHT = 136;
const INNER = 26;
const OUTER = WIDTH / 2 - 44;
// Seen from above and a little to the side, as the starmap opens.
const TILT = 0.42;
const GOLDEN_ANGLE = Math.PI * (3 - Math.sqrt(5));

/*
 * A system drawn as a readout rather than to scale: the bodies keep their orbit
 * order and the direction the game places them in, but their orbits are spaced
 * evenly -- Pyro's outer planets sit several times further out than its inner
 * ones, and to scale they would leave the inner ones in a dot.
 */
export const orbitLayout = (
  bodies: OrbitBody[],
  markers: OrbitMarker[],
): OrbitLayout => {
  const centerX = WIDTH / 2;
  const centerY = HEIGHT / 2;
  const marked = new Set(markers.map((marker) => marker.bodyId));
  const step = bodies.length > 1 ? (OUTER - INNER) / (bodies.length - 1) : 0;

  const placed = bodies.map((body, index): PlacedBody => {
    const orbitX = INNER + index * step;
    const orbitY = orbitX * TILT;
    const [px, py] = body.position ?? [];
    const angle =
      px !== undefined && py !== undefined && (px !== 0 || py !== 0)
        ? Math.atan2(py, px)
        : index * GOLDEN_ANGLE;
    const x = centerX + Math.cos(angle) * orbitX;
    const y = centerY - Math.sin(angle) * orbitY;
    const onRight = x >= centerX;

    return {
      ...body,
      x,
      y,
      orbitX,
      orbitY,
      marked: marked.has(body.id),
      labelX: onRight ? x + 14 : x - 14,
      labelAnchor: onRight ? "start" : "end",
    };
  });

  return {
    width: WIDTH,
    height: HEIGHT,
    centerX,
    centerY,
    starMarked: marked.has(null),
    bodies: placed,
  };
};
