import {
  Box3,
  BufferGeometry,
  Group,
  type Material,
  Mesh,
  type MeshStandardMaterial,
  type Object3D,
  Vector3,
} from "three";
import { GLTFLoader } from "three/examples/jsm/loaders/GLTFLoader.js";
import { mergeGeometries } from "three/examples/jsm/utils/BufferGeometryUtils.js";
import { prepareGltfLoader } from "@/shared/components/HoloViewer/gltfLoader";
import { equipmentItem } from "@/services/fyApi";

// The game's own container of each size, by the equipment it is listed as.
const SLUGS: Record<number, string> = {
  1: "stor-all-1-scu-self-storage-container",
  2: "stor-all-2-scu-self-storage-container",
  4: "stor-all-4-scu-self-storage-container",
  8: "stor-all-8-scu-self-storage-container",
};

// Up to 24,000 triangles and five draws each: a larger load keeps the plain
// boxes with their pictures.
export const MODEL_LIMIT = 150;

export const hasContainerModel = (size: number) => size in SLUGS;

// What is drawn of a container, its box centred on the origin and its length
// along X.
export type ContainerModel = {
  parts: { geometry: BufferGeometry; material: Material }[];
  size: Vector3;
};

export const prepareContainerModel = (scene: Object3D): ContainerModel => {
  scene.updateMatrixWorld(true);

  const byMaterial = new Map<Material, BufferGeometry[]>();
  scene.traverse((node) => {
    const mesh = node as Mesh;
    if (!mesh.isMesh) return;

    const material = mesh.material as Material;
    const geometry = mesh.geometry.clone().applyMatrix4(mesh.matrixWorld);
    byMaterial.set(material, [...(byMaterial.get(material) ?? []), geometry]);
  });

  const bounds = new Box3().setFromObject(scene);
  const center = bounds.getCenter(new Vector3());
  const size = bounds.getSize(new Vector3());
  const turned = size.z > size.x;
  if (turned) [size.x, size.z] = [size.z, size.x];

  const parts = [...byMaterial].map(([material, geometries]) => {
    const geometry =
      geometries.length > 1 ? mergeGeometries(geometries) : geometries[0];
    geometry.translate(-center.x, -center.y, -center.z);
    if (turned) geometry.rotateY(Math.PI / 2);

    // A glued-on decal neither hides what is behind it nor shows its back.
    if (material.transparent) {
      material.depthWrite = false;
      (material as MeshStandardMaterial).polygonOffset = true;
      (material as MeshStandardMaterial).polygonOffsetFactor = -1;
    }

    return { geometry, material };
  });

  return { parts, size };
};

const loading = new Map<number, Promise<ContainerModel | undefined>>();

const loadModel = async (size: number) => {
  const { media } = await equipmentItem(SLUGS[size]);
  const url = media?.holoTextured?.url;
  if (!url) return undefined;

  const { scene } = await prepareGltfLoader(new GLTFLoader()).loadAsync(url);

  return prepareContainerModel(scene);
};

// Loaded once for the page's life; a size that fails keeps its plain box.
const loadContainerModel = (size: number) => {
  let model = loading.get(size);

  if (!model) {
    model = loadModel(size).catch(() => {
      loading.delete(size);

      return undefined;
    });
    loading.set(size, model);
  }

  return model;
};

// A hair smaller than its box, for neighbours to read apart.
const FIT = 0.985;

export const buildContainerModel = (
  { parts, size }: ContainerModel,
  [x, y, z]: [number, number, number],
) => {
  const group = new Group();
  const turned = z > x;

  for (const { geometry, material } of parts) {
    group.add(new Mesh(geometry, material));
  }

  group.scale
    .set(Math.max(x, z) / size.x, y / size.y, Math.min(x, z) / size.z)
    .multiplyScalar(FIT);
  if (turned) group.rotation.y = Math.PI / 2;

  return group;
};

// How long a load waits for its models before it goes ahead without.
const PATIENCE_MS = 4000;

// The models of the sizes wanted, and whether they are all in.
export const useContainerModels = (sizes: () => number[]) => {
  const models = shallowRef<Record<number, ContainerModel>>({});
  const ready = ref(false);

  watch(
    () => sizes().filter(hasContainerModel).join(","),
    async (key, _previous, onCleanup) => {
      const missing = key
        .split(",")
        .filter(Boolean)
        .map(Number)
        .filter((size) => !models.value[size]);

      ready.value = !missing.length;
      if (ready.value) return;

      let stale = false;
      const patience = setTimeout(() => {
        ready.value = true;
      }, PATIENCE_MS);
      onCleanup(() => {
        stale = true;
        clearTimeout(patience);
      });

      const loaded = await Promise.all(missing.map(loadContainerModel));

      const next = { ...models.value };
      missing.forEach((size, index) => {
        const model = loaded[index];
        if (model) next[size] = model;
      });
      models.value = next;

      if (stale) return;
      clearTimeout(patience);
      ready.value = true;
    },
    { immediate: true },
  );

  return { models, ready };
};
