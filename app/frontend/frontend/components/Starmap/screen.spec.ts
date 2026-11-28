import { silhouette } from "./screen";

describe("silhouette", () => {
  it("is the radius over the distance from far away", () => {
    expect(silhouette(1, 1000)).toBeCloseTo(1 / 1000, 6);
  });

  it("reaches past the radius over the distance close up", () => {
    // Seen from three radii out the edge is 6% further out than that.
    expect(silhouette(1, 3) / (1 / 3)).toBeCloseTo(1.0607, 3);
  });

  it("stays finite from inside the sphere", () => {
    expect(Number.isFinite(silhouette(1, 0.5))).toBe(true);
  });
});
