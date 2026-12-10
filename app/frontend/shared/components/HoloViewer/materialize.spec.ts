import { describe, expect, it } from "vitest";
import {
  BoxGeometry,
  Group,
  type LineLoop,
  Mesh,
  MeshBasicMaterial,
} from "three";
import { buildMaterialize, materializeProgress } from "./materialize";

const ship = () => {
  const material = new MeshBasicMaterial();
  const scene = new Group();
  scene.add(new Mesh(new BoxGeometry(4, 2, 10), material));
  scene.position.z = 3;

  return { scene, material };
};

const planeOf = (material: MeshBasicMaterial) => material.clippingPlanes![0];

describe("materializeProgress", () => {
  it("keeps the hull behind the scan until both reach the tail", () => {
    expect(materializeProgress(0)).toEqual({ scan: 0, fill: 0 });

    const middle = materializeProgress(0.5);
    expect(middle.scan).toBeGreaterThan(middle.fill);

    expect(materializeProgress(0.75)).toMatchObject({ scan: 1 });
    expect(materializeProgress(1)).toEqual({ scan: 1, fill: 1 });
  });
});

describe("buildMaterialize", () => {
  it("shows none of the ship at first and all of it at the end", () => {
    const { scene, material } = ship();
    const run = buildMaterialize(scene);
    const hull = scene.children[0] as Mesh;
    const nose = hull.position.clone().setZ(-2);
    const tail = hull.position.clone().setZ(8);

    expect(planeOf(material).distanceToPoint(nose)).toBeLessThan(0);

    run.update(0.6);
    expect(planeOf(material).distanceToPoint(nose)).toBeGreaterThan(0);
    expect(planeOf(material).distanceToPoint(tail)).toBeLessThan(0);

    run.update(1);
    expect(planeOf(material).distanceToPoint(tail)).toBeGreaterThan(0);
  });

  it("leaves the model as it was once done", () => {
    const { scene, material } = ship();
    const run = buildMaterialize(scene);
    const parent = new Group().add(run.root);

    run.finish();

    expect(material.clippingPlanes).toBeNull();
    expect(parent.children).toHaveLength(0);
    expect(scene.children).toHaveLength(1);
  });

  it("hides a part that lands while it runs, and lets it go after", () => {
    const { scene } = ship();
    const run = buildMaterialize(scene);
    const material = new MeshBasicMaterial();
    scene.add(new Mesh(new BoxGeometry(), material));

    run.update(0.1);
    expect(material.clippingPlanes).toHaveLength(1);

    run.finish();
    expect(material.clippingPlanes).toBeNull();
  });

  it("frees a material cloned from a clipped one", () => {
    const { scene, material } = ship();
    const run = buildMaterialize(scene);
    const copy = material.clone();
    scene.add(new Mesh(new BoxGeometry(), copy));

    run.finish();

    expect(copy.clippingPlanes).toBeNull();
  });

  it("draws the scan only while it passes", () => {
    const run = buildMaterialize(ship().scene);
    const frame = run.root.children.find(
      (child) => (child as LineLoop).isLine,
    )!;

    expect(frame.visible).toBe(false);
    run.update(0.4);
    expect(frame.visible).toBe(true);
    run.update(0.8);
    expect(frame.visible).toBe(false);
  });
});
