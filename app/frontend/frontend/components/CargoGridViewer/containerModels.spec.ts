import { describe, expect, it } from "vitest";
import {
  Box3,
  BoxGeometry,
  Group,
  Mesh,
  MeshStandardMaterial,
  Vector3,
} from "three";
import {
  buildContainerModel,
  hasContainerModel,
  prepareContainerModel,
} from "./containerModels";

// Stands on the floor with its length along Z, as the game's do.
const exported = () => {
  const scene = new Group();
  const body = new MeshStandardMaterial();
  const decals = new MeshStandardMaterial({ transparent: true });

  for (const material of [body, body, decals]) {
    const mesh = new Mesh(new BoxGeometry(1.2, 1.25, 2.4), material);
    mesh.position.y = 0.625;
    scene.add(mesh);
  }

  return { scene, decals };
};

describe("container models", () => {
  it("has one for the sizes the game has a container of", () => {
    expect([1, 2, 4, 8, 16, 24, 32].filter(hasContainerModel)).toEqual([
      1, 2, 4, 8,
    ]);
  });

  it("draws each material once", () => {
    const { scene, decals } = exported();
    const { parts } = prepareContainerModel(scene);

    expect(parts).toHaveLength(2);
    expect(decals.depthWrite).toBe(false);
  });

  it.each([[[2.5, 1.25, 1.25]], [[1.25, 1.25, 2.5]]] as [
    number,
    number,
    number,
  ][][])("fills a box of %j", (dimensions) => {
    const model = prepareContainerModel(exported().scene);
    const box = new Box3().setFromObject(
      buildContainerModel(model, dimensions),
    );
    const size = box.getSize(new Vector3());
    const center = box.getCenter(new Vector3());

    dimensions.forEach((length, axis) => {
      expect(size.getComponent(axis)).toBeLessThan(length);
      expect(size.getComponent(axis)).toBeGreaterThan(length * 0.97);
      expect(center.getComponent(axis)).toBeCloseTo(0);
    });
  });
});
