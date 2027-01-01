import { parseCoordinates, positionAt, systemAt } from "./markerPosition";

describe("markerPosition", () => {
  const daymar: [number, number, number] = [
    -18930539539.5, -2610158765.5, 295200,
  ];

  it("reads what the game copies", () => {
    expect(
      parseCoordinates(
        "Coordinates: x:-18930539539.5 y:-2610158765.5 z:295200.0",
      ),
    ).toEqual(daymar);
    expect(parseCoordinates("x: 1e3 y: -2 z: 0.5")).toEqual([1000, -2, 0.5]);
  });

  it("takes nothing that lacks a number, or is out of this world", () => {
    expect(parseCoordinates("")).toBeNull();
    expect(parseCoordinates("Daymar")).toBeNull();
    expect(parseCoordinates("x:1 y:2")).toBeNull();
    expect(parseCoordinates("x:1e13 y:2 z:3")).toBeNull();
  });

  it("knows the moon the coordinates are on, whatever system was picked", () => {
    expect(systemAt(daymar)).toBe("stanton");
    expect(positionAt(daymar, "pyro")).toMatchObject({
      system: "stanton",
      body: "Stanton2b",
      pos: daymar,
    });
  });

  it("leaves open space to the system that was picked", () => {
    expect(systemAt([5e9, 0, 0])).toBeNull();
    expect(positionAt([5e9, 0, 0], "pyro")).toMatchObject({
      system: "pyro",
      body: null,
    });
  });
});
