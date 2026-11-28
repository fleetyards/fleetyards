/**
 * How far a sphere reaches from its centre on screen, as the tangent of the
 * angle it covers. Close up a sphere covers more than its radius over its
 * distance: the edge the eye sees is where the lines of sight graze it, which
 * is nearer the camera than the centre is.
 */
export const silhouette = (radius: number, away: number) =>
  radius /
  Math.sqrt(Math.max(away * away - radius * radius, (radius * 1e-3) ** 2));

export interface ScreenMarker {
  key: string;
  x: number;
  y: number;
  // Across, in pixels.
  size: number;
}

/**
 * Markers that touch on screen gathered into one: the first of them in the
 * order given stands for the rest. Ordered by what matters most, so a station
 * is not hidden behind the shelter next to it.
 */
export const groupMarkers = (markers: ScreenMarker[], gap = 2) => {
  const heads: (ScreenMarker & { members: string[] })[] = [];

  for (const marker of markers) {
    const head = heads.find(
      (other) =>
        Math.hypot(other.x - marker.x, other.y - marker.y) <
        (other.size + marker.size) / 2 + gap,
    );

    if (head) head.members.push(marker.key);
    else heads.push({ ...marker, members: [] });
  }

  return new Map(
    heads
      .filter((head) => head.members.length)
      .map((head) => [head.key, head.members]),
  );
};
