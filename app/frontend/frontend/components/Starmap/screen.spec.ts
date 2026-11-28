import { groupMarkers, silhouette } from "./screen";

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

describe("groupMarkers", () => {
  const marker = (key: string, x: number, y = 0, size = 15) => ({
    key,
    x,
    y,
    size,
  });

  it("gathers touching markers under the first of them", () => {
    const groups = groupMarkers([
      marker("station", 0),
      marker("outpost", 10),
      marker("shelter", 5, 8),
    ]);

    expect(groups).toEqual(new Map([["station", ["outpost", "shelter"]]]));
  });

  it("leaves markers apart from each other alone", () => {
    expect(groupMarkers([marker("a", 0), marker("b", 40)]).size).toBe(0);
  });

  it("does not chain a group across markers that only touch its members", () => {
    const groups = groupMarkers([
      marker("a", 0),
      marker("b", 14),
      marker("c", 28),
    ]);

    expect(groups).toEqual(new Map([["a", ["b"]]]));
  });
});
