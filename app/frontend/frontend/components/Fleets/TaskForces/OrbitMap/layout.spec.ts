import { describe, expect, it } from "vitest";
import { orbitLayout } from "./layout";

const AU = 1.5e11;

describe("orbitLayout", () => {
  it("keeps orbit order and spaces the orbits evenly", () => {
    const layout = orbitLayout(
      [
        { id: "inner", name: "Inner", position: [AU, 0, 0] },
        { id: "middle", name: "Middle", position: [0, AU * 3, 0] },
        { id: "outer", name: "Outer", position: [-AU * 20, 0, 0] },
      ],
      [],
    );

    const [inner, middle, outer] = layout.bodies;
    expect(inner.orbitX).toBeLessThan(middle.orbitX);
    expect(middle.orbitX - inner.orbitX).toBeCloseTo(
      outer.orbitX - middle.orbitX,
    );
  });

  it("places a body in the direction the game gives it", () => {
    const layout = orbitLayout(
      [
        { id: "east", name: "East", position: [AU, 0, 0] },
        { id: "north", name: "North", position: [0, AU, 0] },
      ],
      [],
    );

    const [east, north] = layout.bodies;
    expect(east.x).toBeGreaterThan(layout.centerX);
    expect(east.y).toBeCloseTo(layout.centerY);
    // Up the page, since the SVG counts y downwards.
    expect(north.y).toBeLessThan(layout.centerY);
    expect(north.x).toBeCloseTo(layout.centerX);
  });

  it("marks the bodies Task Forces are stationed at, and the star for none", () => {
    const layout = orbitLayout(
      [
        { id: "hurston", name: "Hurston", position: [AU, 0, 0] },
        { id: "crusader", name: "Crusader", position: [-AU, 0, 0] },
      ],
      [{ bodyId: "crusader" }, { bodyId: null }],
    );

    expect(layout.bodies.map((body) => body.marked)).toEqual([false, true]);
    expect(layout.starMarked).toBe(true);
  });

  it("labels a body on the left towards the left", () => {
    const layout = orbitLayout(
      [{ id: "west", name: "West", position: [-AU, 0, 0] }],
      [{ bodyId: "west" }],
    );

    expect(layout.bodies[0].labelAnchor).toBe("end");
    expect(layout.bodies[0].labelX).toBeLessThan(layout.bodies[0].x);
  });
});
