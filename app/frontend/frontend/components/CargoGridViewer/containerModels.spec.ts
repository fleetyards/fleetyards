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
  type ContainerModel,
  modelMatrix,
  prepareContainerModel,
  drawnAsModels,
  MODEL_LIMIT,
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

const placed = (
  model: ContainerModel,
  dimensions: [number, number, number],
) => {
  const group = new Group();
  group.applyMatrix4(modelMatrix(model, dimensions));
  for (const { geometry } of model.parts) group.add(new Mesh(geometry));

  return group;
};

describe("container models", () => {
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
    const box = new Box3().setFromObject(placed(model, dimensions));
    const size = box.getSize(new Vector3());
    const center = box.getCenter(new Vector3());

    dimensions.forEach((length, axis) => {
      expect(size.getComponent(axis)).toBeLessThan(length);
      expect(size.getComponent(axis)).toBeGreaterThan(length * 0.97);
      expect(center.getComponent(axis)).toBeCloseTo(0);
    });
  });

  it.each([
    ["at its own size", [5, 2.5, 2.5], [2.4, 1.25, 1.2]],
    ["no larger than its box", [1.25, 1.25, 1.25], [1.25, 0.651, 0.625]],
  ] as [string, [number, number, number], number[]][])(
    "stands an item on the floor %s",
    (_name, dimensions, expected) => {
      const model = {
        ...prepareContainerModel(exported().scene),
        keepsShape: true,
      };
      const box = new Box3().setFromObject(placed(model, dimensions));
      const size = box.getSize(new Vector3());

      expected.forEach((length, axis) => {
        expect(size.getComponent(axis)).toBeCloseTo(length * 0.985, 2);
      });
      expect(box.min.y).toBeCloseTo(-dimensions[1] / 2, 1);
    },
  );
});

describe("drawnAsModels", () => {
  const crates = (count: number) => Array.from({ length: count }, () => ({}));
  const items = (count: number) =>
    Array.from({ length: count }, () => ({ item: { id: "pod" } }));

  it("draws a load that is small enough whole", () => {
    expect(drawnAsModels([...items(2), ...crates(148)])).toHaveLength(150);
  });

  it("gives up the crates before the items", () => {
    expect(drawnAsModels([...items(2), ...crates(MODEL_LIMIT)])).toEqual(
      items(2),
    );
  });

  it("draws nothing of too many items", () => {
    expect(drawnAsModels(items(MODEL_LIMIT + 1))).toEqual([]);
  });
});
