import { describe, expect, it } from "vitest";
import {
  BoxGeometry,
  Group,
  type InstancedMesh,
  Matrix4,
  MeshStandardMaterial,
  Vector3,
} from "three";
import {
  containerAnchor,
  createContainerInstances,
} from "./containerInstances";
import { type ContainerModel } from "./containerModels";

const model = (): ContainerModel => ({
  parts: [
    { geometry: new BoxGeometry(), material: new MeshStandardMaterial() },
    { geometry: new BoxGeometry(), material: new MeshStandardMaterial() },
  ],
  size: new Vector3(1, 1, 1),
});

const holding = (scene: Group, x: number) => {
  const holder = new Group();
  holder.position.x = x;
  const anchor = containerAnchor([1, 1, 1]);
  holder.add(anchor);
  scene.add(holder);

  return { holder, anchor };
};

const counts = (group: Group) =>
  (group.children as InstancedMesh[]).map(({ count }) => count);

describe("createContainerInstances", () => {
  it("draws every container of a model in one draw per part", () => {
    const scene = new Group();
    const crate = model();
    const instances = createContainerInstances();
    scene.add(instances.group);

    for (const x of [0, 2, 4]) {
      const { anchor } = holding(scene, x);
      instances.add(`c${x}`, anchor, crate, new Matrix4());
    }
    instances.update(scene);

    expect(counts(instances.group)).toEqual([3, 3, 0, 0]);

    const placed = new Matrix4();
    const [first] = instances.group.children as InstancedMesh[];
    first.getMatrixAt(2, placed);
    expect(new Vector3().setFromMatrixPosition(placed).x).toBe(4);
  });

  it("leaves out what is hidden and fades in what is arriving", () => {
    const scene = new Group();
    const crate = model();
    const instances = createContainerInstances();
    scene.add(instances.group);

    const waiting = holding(scene, 0);
    const arriving = holding(scene, 2);
    instances.add("a", waiting.anchor, crate, new Matrix4());
    instances.add("b", arriving.anchor, crate, new Matrix4());
    waiting.holder.visible = false;
    arriving.holder.userData.opacity = 0.5;
    instances.update(scene);

    expect(counts(instances.group)).toEqual([0, 0, 1, 1]);
  });

  it("stops drawing a model none is left of", () => {
    const scene = new Group();
    const instances = createContainerInstances();
    const { anchor } = holding(scene, 0);
    instances.add("a", anchor, model(), new Matrix4());
    instances.update(scene);

    instances.remove("a", anchor);
    instances.update(scene);

    expect(instances.group.children).toHaveLength(0);
  });
});
