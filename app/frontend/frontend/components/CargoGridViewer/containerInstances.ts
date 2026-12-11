import {
  BoxGeometry,
  type BufferGeometry,
  DynamicDrawUsage,
  Group,
  InstancedBufferAttribute,
  InstancedMesh,
  type Material,
  Matrix4,
  Mesh,
  MeshBasicMaterial,
  type MeshStandardMaterial,
  type Object3D,
} from "three";
import { type InjectionKey } from "vue";
import { type ContainerModel } from "./containerModels";

const OPACITY = "instanceOpacity";

// Each container drawn with its own opacity, as it fades in.
const fadingCopy = (material: Material) => {
  const copy = material.clone();
  copy.transparent = true;
  copy.onBeforeCompile = (shader) => {
    shader.vertexShader = shader.vertexShader
      .replace(
        "#include <common>",
        `#include <common>\nattribute float ${OPACITY};\nvarying float vInstanceOpacity;`,
      )
      .replace(
        "#include <begin_vertex>",
        `#include <begin_vertex>\nvInstanceOpacity = ${OPACITY};`,
      );
    shader.fragmentShader = shader.fragmentShader
      .replace(
        "#include <common>",
        "#include <common>\nvarying float vInstanceOpacity;",
      )
      .replace(
        "#include <opaque_fragment>",
        "diffuseColor.a *= vInstanceOpacity;\n#include <opaque_fragment>",
      );
  };
  copy.customProgramCacheKey = () => OPACITY;

  return copy;
};

const matrices = (capacity: number) => {
  const attribute = new InstancedBufferAttribute(
    new Float32Array(capacity * 16),
    16,
  );
  attribute.setUsage(DynamicDrawUsage);

  return attribute;
};

// One draw per part for the containers of a model that are in place, and one
// for those still fading in. The parts share their containers' matrices.
const batchOf = (model: ContainerModel, capacity: number) => {
  const settled = matrices(capacity);
  const fading = matrices(capacity);
  const opacities = new InstancedBufferAttribute(new Float32Array(capacity), 1);
  opacities.setUsage(DynamicDrawUsage);

  const instanced = (
    geometry: BufferGeometry,
    material: Material,
    placed: InstancedBufferAttribute,
  ) => {
    const mesh = new InstancedMesh(geometry, material, capacity);
    mesh.instanceMatrix = placed;
    // Its bounds would be those of the first frame's containers.
    mesh.frustumCulled = false;
    mesh.count = 0;

    return mesh;
  };

  const fadedMaterials = model.parts.map(({ material }) =>
    fadingCopy(material),
  );
  const settledMeshes = model.parts.map(({ geometry, material }) =>
    instanced(geometry, material, settled),
  );
  const fadingMeshes = model.parts.map(({ geometry }, index) => {
    geometry.setAttribute(OPACITY, opacities);

    return instanced(geometry, fadedMaterials[index], fading);
  });

  return {
    capacity,
    settled,
    fading,
    opacities,
    meshes: [...settledMeshes, ...fadingMeshes],
    settledMeshes,
    fadingMeshes,
    fadedMaterials,
  };
};

type Batch = ReturnType<typeof batchOf>;

type Placed = { anchor: Object3D; matrix: Matrix4 };

const HIT_BOX = new BoxGeometry(1, 1, 1);
const HIT_MATERIAL = new MeshBasicMaterial();

// Where a container drawn as a model sits, and what a pointer finds of it: the
// model itself is drawn with all others of its kind.
export const containerAnchor = ([x, y, z]: [number, number, number]) => {
  const anchor = new Group();

  const hit = new Mesh(HIT_BOX, HIT_MATERIAL);
  hit.scale.set(x, y, z);
  hit.visible = false;
  anchor.add(hit);

  return anchor;
};

// Draws the containers of each model at once, wherever their anchors are. The
// group an anchor is in hides it while it waits to drop, and fades it in by
// its `userData.opacity`.
export const createContainerInstances = () => {
  const group = new Group();
  const placed = new Map<ContainerModel, Map<string, Placed>>();
  const batches = new Map<ContainerModel, Batch>();
  const world = new Matrix4();

  const drop = (model: ContainerModel) => {
    const batch = batches.get(model);
    if (!batch) return;

    group.remove(...batch.meshes);
    for (const material of batch.fadedMaterials) material.dispose();
    batches.delete(model);
  };

  const add = (
    key: string,
    anchor: Object3D,
    model: ContainerModel,
    matrix: Matrix4,
  ) => {
    const entries = placed.get(model) ?? new Map<string, Placed>();
    entries.set(key, { anchor, matrix });
    placed.set(model, entries);
  };

  const remove = (key: string, anchor: Object3D) => {
    for (const [model, entries] of placed) {
      if (entries.get(key)?.anchor !== anchor) continue;

      entries.delete(key);
      if (!entries.size) {
        placed.delete(model);
        drop(model);
      }
    }
  };

  const batchFor = (model: ContainerModel, count: number) => {
    const current = batches.get(model);
    if (current && current.capacity >= count) return current;

    drop(model);
    const batch = batchOf(model, Math.max(16, count * 2));
    group.add(...batch.meshes);
    batches.set(model, batch);

    return batch;
  };

  // Called once a frame, after the anchors have moved.
  const update = (scene: Object3D) => {
    scene.updateMatrixWorld();

    for (const [model, entries] of placed) {
      const batch = batchFor(model, entries.size);
      let settled = 0;
      let fading = 0;

      for (const { anchor, matrix } of entries.values()) {
        const holder = anchor.parent;
        if (!holder?.visible) continue;

        world.multiplyMatrices(anchor.matrixWorld, matrix);
        const opacity = (holder.userData.opacity as number | undefined) ?? 1;

        if (opacity < 1) {
          world.toArray(batch.fading.array, fading * 16);
          batch.opacities.array[fading] = opacity;
          fading += 1;
        } else {
          world.toArray(batch.settled.array, settled * 16);
          settled += 1;
        }
      }

      for (const mesh of batch.settledMeshes) mesh.count = settled;
      for (const mesh of batch.fadingMeshes) mesh.count = fading;
      batch.settled.needsUpdate = settled > 0;
      batch.fading.needsUpdate = fading > 0;
      batch.opacities.needsUpdate = fading > 0;

      // Lit by whatever room the originals were given since.
      batch.fadedMaterials.forEach((material, index) => {
        const original = model.parts[index].material as MeshStandardMaterial;
        const faded = material as MeshStandardMaterial;
        if (faded.envMap === original.envMap) return;

        faded.envMap = original.envMap;
        faded.needsUpdate = true;
      });
    }
  };

  const dispose = () => {
    for (const model of [...batches.keys()]) drop(model);
    placed.clear();
  };

  return { group, add, remove, update, dispose };
};

export type ContainerInstances = ReturnType<typeof createContainerInstances>;

export const containerInstancesKey: InjectionKey<ContainerInstances> =
  Symbol("containerInstances");
