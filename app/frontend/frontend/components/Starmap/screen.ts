/**
 * How far a sphere reaches from its centre on screen, as the tangent of the
 * angle it covers. Close up a sphere covers more than its radius over its
 * distance: the edge the eye sees is where the lines of sight graze it, which
 * is nearer the camera than the centre is.
 */
export const silhouette = (radius: number, away: number) =>
  radius /
  Math.sqrt(Math.max(away * away - radius * radius, (radius * 1e-3) ** 2));
