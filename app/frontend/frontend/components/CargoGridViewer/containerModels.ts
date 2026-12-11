import {
  Box3,
  BufferGeometry,
  type Material,
  Matrix4,
  type Mesh,
  type MeshStandardMaterial,
  type Object3D,
  Quaternion,
  Vector3,
} from "three";
import { GLTFLoader } from "three/examples/jsm/loaders/GLTFLoader.js";
import { mergeGeometries } from "three/examples/jsm/utils/BufferGeometryUtils.js";
import { prepareGltfLoader } from "@/shared/components/HoloViewer/gltfLoader";
import { type ContainerLook } from "./containerLooks";

// Up to 56,000 triangles and five draws each: a fast desktop GPU keeps 60 fps
// with 300 of them and drops to 40 at 500. A larger load keeps the plain boxes
// with their pictures.
export const MODEL_LIMIT = 300;

// Crates are the first to lose their models, so that what is not one is still
// told apart on a full ship.
export const drawnAsModels = <Loaded extends { item?: unknown }>(
  load: Loaded[],
): Loaded[] => {
  const wanted =
    load.length > MODEL_LIMIT ? load.filter(({ item }) => item) : load;

  return wanted.length > MODEL_LIMIT ? [] : wanted;
};

// What is drawn of a container, its box centred on the origin and its length
// along X.
export type ContainerModel = {
  parts: { geometry: BufferGeometry; material: Material }[];
  size: Vector3;
  // Not stretched to fill its box.
  keepsShape?: boolean;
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

const loading = new Map<string, Promise<ContainerModel | undefined>>();

const loadModel = async (look: ContainerLook) => {
  const url = await look.url();
  if (!url) return undefined;

  const loader = prepareGltfLoader(new GLTFLoader());
  const [{ scene }, frame] = await Promise.all([
    loader.loadAsync(url),
    look.frameUrl
      ? loader.loadAsync(look.frameUrl).catch(() => undefined)
      : undefined,
  ]);

  if (frame) scene.add(frame.scene);

  return { ...prepareContainerModel(scene), keepsShape: look.keepsShape };
};

// Loaded once for the page's life; a look that fails keeps its plain box.
const loadContainerModel = (look: ContainerLook) => {
  let model = loading.get(look.id);

  if (!model) {
    model = loadModel(look).catch(() => {
      loading.delete(look.id);

      return undefined;
    });
    loading.set(look.id, model);
  }

  return model;
};

// A hair smaller than its box, for neighbours to read apart.
const FIT = 0.985;

const UP = new Vector3(0, 1, 0);

// Where a model sits in a box of the given dimensions, centred on the box.
export const modelMatrix = (
  { size, keepsShape }: ContainerModel,
  [x, y, z]: [number, number, number],
) => {
  const scale = new Vector3(
    Math.max(x, z) / size.x,
    y / size.y,
    Math.min(x, z) / size.z,
  );
  const position = new Vector3();

  // As large as it is, unless its box is too small for it, and on the floor.
  if (keepsShape) {
    const fitted = Math.min(1, scale.x, scale.y, scale.z);
    scale.setScalar(fitted);
    position.y = (size.y * fitted - y) / 2;
  }

  scale.multiplyScalar(FIT);
  const rotation = new Quaternion();
  if (z > x) rotation.setFromAxisAngle(UP, Math.PI / 2);

  return new Matrix4().compose(position, rotation, scale);
};

// How long a load waits for its models before it goes ahead without.
const PATIENCE_MS = 4000;

// The models of the looks wanted, and whether they are all in. Nothing is while
// the looks themselves are still being asked for.
export const useContainerModels = (
  looks: () => ContainerLook[],
  pending: () => boolean = () => false,
) => {
  const models = shallowRef<Record<string, ContainerModel>>({});
  const ready = ref(false);

  watch(
    [
      () =>
        [...looks()]
          .map(({ id }) => id)
          .sort()
          .join(","),
      pending,
    ],
    async (_wanted, _previous, onCleanup) => {
      const missing = looks().filter(({ id }) => !models.value[id]);

      ready.value = !pending() && !missing.length;
      if (ready.value) return;

      let stale = false;
      const patience = setTimeout(() => {
        ready.value = true;
      }, PATIENCE_MS);
      onCleanup(() => {
        stale = true;
        clearTimeout(patience);
      });

      if (pending()) return;

      const loaded = await Promise.all(missing.map(loadContainerModel));

      const next = { ...models.value };
      missing.forEach(({ id }, index) => {
        const model = loaded[index];
        if (model) next[id] = model;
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
