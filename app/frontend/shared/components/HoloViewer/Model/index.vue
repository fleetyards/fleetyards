<!-- eslint-disable import/no-self-import -->
<script lang="ts">
export default {
  name: "HoloViewerModel",
};
</script>

<script setup lang="ts">
import { useLoader, useLoop, useTres } from "@tresjs/core";
import {
  AnimationMixer,
  type Material,
  type Object3D,
  type Texture,
  type SkinnedMesh,
  DoubleSide,
  FrontSide,
  Box3,
  Matrix4,
  Quaternion,
  Vector3,
  Group,
  type AnimationClip,
  Mesh,
  type BoxGeometry,
  type Camera,
  MeshBasicMaterial,
  Color,
  type BufferGeometry,
  EdgesGeometry,
  LineBasicMaterial,
  LineSegments,
  MeshPhongMaterial,
  MeshLambertMaterial,
  LoadingManager,
  NoColorSpace,
  SRGBColorSpace,
  TextureLoader,
  Raycaster,
  Vector2,
  type WebGLRenderer,
} from "three";
import { surfaceArea, surfaceLayers } from "../surfaceArea";
import { GLTFLoader } from "three/examples/jsm/loaders/GLTFLoader.js";
import { extrasLoadingManager, prepareGltfLoader } from "../gltfLoader";
import { gridScale } from "../gridScale";
import {
  applyStencilMap,
  BODY_SUFFIX,
  partMaterials,
  preparePaintMap,
} from "../paintMaps";
import {
  disposeCharacter,
  dressHead,
  dressNeck,
  keepRestPose,
  fitPieceToFace,
  loadCharacter,
  type LoadedCharacter,
} from "../character/applyCharacter";
import { awaitCharacter } from "../character/awaitCharacter";
import { buildPedestal, disposePedestal } from "../pedestal";
import {
  bindToBones,
  bodyRegion,
  bonesByName,
  buildRigLights,
  rigLightsKey,
  type RigAttachment,
  type RigPiece,
  cloneRigPiece,
  loadClips,
  rigLayoutKey,
} from "../rig";
import {
  applyHighlights,
  buildMounts,
  cloneShared,
  disposeTextures,
  loadHolo,
  MODULE_COLOR,
  mountsHighlightKey,
  mountsLayoutKey,
  releaseMountCache,
  retainMountCache,
} from "../mounts";
import {
  applyBoxHighlights,
  boxesHighlightKey,
  boxesLayoutKey,
  buildBoxes,
  disposeBoxes,
  revealBoxes,
} from "../boxes";
import {
  buildCargo,
  cargoLayoutKey,
  cargoTargets,
  disposeCargo,
  pointCargo,
  revealCargo,
} from "../cargo";
import {
  bindDoors,
  type BoundDoor,
  buildDoorTargets,
  disposeDoorTargets,
  doorsLayoutKey,
  type DoorMarks,
  markDoors,
  pointDoorTarget,
  poseDoor,
  unmarkDoors,
} from "../doors";
import {
  builtInsKey,
  markBuiltIns,
  paintBuiltIns,
  unmarkBuiltIns,
} from "../builtIns";
import {
  buildMaterialize,
  type Materialize,
  MATERIALIZE_SECONDS,
} from "../materialize";
import {
  prefersReducedMotion,
  retarget,
  stepTween,
  type Tween,
} from "../reveal";
import { type Pointed, type TapKind, tapActs } from "../tap";
import { type HoloModel } from "../index.vue";

type Props = {
  model: HoloModel;
  color?: string;
  onGrid?: boolean;
  mobile?: boolean;
  offsetModel?: HoloModel;
  windowColor?: string;
  // See-through, with the mesh's wireframe drawn over it.
  hologram?: boolean;
  // Mounted parts answer the pointer, named by their mount's id.
  pickable?: boolean;
  // Shown full screen: a figure stands without its pedestal there.
  fullscreen?: boolean;
};

const props = withDefaults(defineProps<Props>(), {
  color: "#428bca",
  onGrid: false,
  mobile: false,
  offsetModel: undefined,
  windowColor: "#1d3d59",
  hologram: false,
  pickable: false,
  fullscreen: false,
});

// One pair for the whole holo, made once: a colour change recolours them
// rather than handing every mesh a fresh pair and leaving the old ones on the
// GPU.
const side = props.mobile ? FrontSide : DoubleSide;
// Both faces in one go: three draws a see-through two-sided material twice and
// works its shader out afresh for each, every frame, which kept a loadout's
// hundreds of parts at full CPU while the holo turned.
const sides = { side, forceSinglePass: true };
// A hologram has no shine: a highlight that follows the eye would brighten a
// part from one angle and not another.
const MaterialClass =
  props.mobile || props.hologram ? MeshLambertMaterial : MeshPhongMaterial;

// A hologram's hull is see-through, for the parts to stand out against: one
// layer of it, its nearest surface, however much the ship holds.
const hologramLook = props.hologram
  ? { transparent: true, opacity: 0.4, depthWrite: false }
  : {};

const material = new MaterialClass({
  color: props.color,
  ...sides,
  ...hologramLook,
});

// A module's hull, in a colour of its own so it reads as the part fitted
// inside the ship. Drawn through the ship's hull, as a part is, and so through
// itself: every layer adds up, so each is thinner than the hull's one.
const MODULE_HULL_OPACITY = 0.22;
const MODULE_HULL_HIGHLIGHT_OPACITY = 0.38;

const moduleMaterial = new MaterialClass({
  color: MODULE_COLOR,
  ...sides,
  ...hologramLook,
  ...(props.hologram ? { opacity: MODULE_HULL_OPACITY, depthTest: false } : {}),
});

// Pointed at, or open in the editor.
const moduleHighlightMaterial = moduleMaterial.clone();
moduleHighlightMaterial.color.set(MODULE_COLOR).offsetHSL(0, 0, 0.1);
if (props.hologram)
  moduleHighlightMaterial.opacity = MODULE_HULL_HIGHLIGHT_OPACITY;

// Faint over a dark page, a hull lit only by the light reads as black on the
// side turned from it: a hologram glows evenly in its own colour.
const HULL_EMISSIVE = 0.6;

const updateHullGlow = () => {
  if (props.hologram) {
    material.emissive.set(props.color).multiplyScalar(HULL_EMISSIVE);
    moduleMaterial.emissive.set(MODULE_COLOR).multiplyScalar(HULL_EMISSIVE);
    moduleHighlightMaterial.emissive
      .copy(moduleHighlightMaterial.color)
      .multiplyScalar(HULL_EMISSIVE);
  }
};

updateHullGlow();

// A part the viewer has picked out, in the gold the grid's sections use.
const HIGHLIGHT_COLOR = new Color("#fbb03b");

// Mounted parts a brighter, fuller blue than the hull in a hologram: inside
// the see-through hull, in its own colour, a cooler or a drive is lost in it.
const PART_SATURATION = props.hologram ? 0.2 : 0;
const PART_LIGHTNESS = props.hologram ? 0.1 : 0;
const PART_OPACITY = 0.8;
const partColor = new Color();

const updatePartColor = () =>
  partColor.set(props.color).offsetHSL(0, PART_SATURATION, PART_LIGHTNESS);

// A coloured part keeps its colour on its unlit side, and lights up towards
// white when picked out: the gold would read as one of the colours.
const PART_EMISSIVE = 0.15;
const WHITE = new Color("#ffffff");
const COLORED_HIGHLIGHT = 0.55;

// The hologram's layers in a fixed order. Sorted by distance instead, a part
// sat over the hull from one side and under it from the other, and a body and
// its own lines -- at the same distance but for a rounding -- swapped from one
// part to the next: lines over the body read as a bright part, lines under it
// as a dim one. Lines go over their body everywhere.
// A module's hull after the ship's, before the parts fitted in it.
const RENDER_ORDER = props.hologram
  ? { hullWire: 1, module: 1.5, part: 2, partWire: 3, overlay: 4 }
  : { hullWire: 0, module: 0, part: 0, partWire: 0, overlay: 1 };

updatePartColor();

// The hologram's mesh lines: only the edges where the surface turns, not every
// triangle -- a hull's few hundred thousand made every frame crawl -- worked
// out once per geometry and shared by every copy of a part.
const EDGE_ANGLE = 20;
const edgesOf = new WeakMap<BufferGeometry, EdgesGeometry>();

// Finding the edges walks every triangle on the main thread: an Ironclad's
// hull, at nine million points, held the page for good. A mesh that large
// keeps its see-through body without the lines.
const EDGE_POINT_LIMIT = 500_000;

const edgesFor = (geometry: BufferGeometry) => {
  let edges = edgesOf.get(geometry);

  if (!edges) {
    edges = new EdgesGeometry(geometry, EDGE_ANGLE);
    edgesOf.set(geometry, edges);
  }

  return edges;
};

// The silhouette's outline, faint enough to leave the parts the brightest
// thing in the holo.
const WIRE_OPACITY = props.hologram ? 0.3 : 0.35;
// Fainter on a part: drawn over its body, its dense lines at the hull's
// strength washed it out to near white.
const PART_WIRE_OPACITY = 0.25;
const HIGHLIGHT_WIRE_OPACITY = 0.7;

const wireLook = { transparent: true, depthWrite: false };

// Only a hologram hull's nearest surface takes its colour: drawn through, a
// large ship's many inner layers added up to a far brighter hull than a
// fighter's few. Its depth goes down first, unseen, and pushed back a little
// so the surface and its edges drawn at that depth still pass.
const depthMaterial = new MeshBasicMaterial({
  colorWrite: false,
  ...sides,
  polygonOffset: true,
  polygonOffsetFactor: 1,
  polygonOffsetUnits: 1,
});

const wireMaterial = new LineBasicMaterial({
  color: props.color,
  opacity: WIRE_OPACITY,
  ...wireLook,
});

// A module's edges in its own colour, and a little stronger than the hull's.
const MODULE_WIRE_OPACITY = 0.45;

const moduleWireMaterial = new LineBasicMaterial({
  color: MODULE_COLOR,
  opacity: MODULE_WIRE_OPACITY,
  ...wireLook,
  ...(props.hologram ? { depthTest: false } : {}),
});
// The hull's inside, seen through its one surface: every layer drawn faint,
// the fainter the more surface the ship has for its size, so a large ship's
// decks show as well as a fighter's few without it shining brighter.
const INTERIOR_OPACITY = 0.25;
const interiorMaterial = new MaterialClass({
  color: props.color,
  ...sides,
  transparent: true,
  opacity: INTERIOR_OPACITY,
  depthTest: false,
  depthWrite: false,
});

const fitInteriorOpacity = (hull: Mesh[]) => {
  if (!hull.length) return;

  let area = 0;
  const box = new Box3();
  const scale = new Vector3();

  for (const mesh of hull) {
    mesh.updateWorldMatrix(true, false);
    scale.setFromMatrixScale(mesh.matrixWorld);
    area += surfaceArea(mesh.geometry) * Math.abs(scale.x * scale.y);
    box.expandByObject(mesh);
  }

  interiorMaterial.opacity =
    INTERIOR_OPACITY / surfaceLayers(area, box.getSize(new Vector3()));
};

// Under the hull's surface, over its windows.
const INTERIOR_RENDER_ORDER = -0.5;

const windowMaterial = new MaterialClass({
  color: props.windowColor,
  opacity: 0.8,
  transparent: true,
  ...sides,
  ...(props.hologram ? { depthWrite: false } : {}),
});

// Sorted by distance, a window would land over the hull at some angles and
// under it at others, and the far side's glass would come and go as the holo
// turns. Drawn first, the hull always washes over it.
const WINDOW_RENDER_ORDER = props.hologram ? -1 : 0;

const windowRefs = ["window", "glass"];

// The export's own materials and their textures are replaced on load, and
// nothing else holds them.
const disposeOriginal = (original: Material | Material[]) => {
  for (const entry of Array.isArray(original) ? original : [original]) {
    if (
      entry === material ||
      entry === windowMaterial ||
      entry === wireMaterial
    ) {
      continue;
    }

    disposeTextures(entry);
    entry.dispose();
  }
};

const mountColor = (node: Object3D): string | undefined => {
  for (let current: Object3D | null = node; current; current = current.parent) {
    if (current.userData.color) return current.userData.color;
  }

  return undefined;
};

// A part's colour pair: its mount's in a hologram, or the holo's own with the
// gold.
const paintEntry = (entry: Fading) => {
  const color = props.hologram ? mountColor(entry.mesh) : undefined;

  if (color) {
    entry.base.set(color);
    entry.highlight.copy(entry.base).lerp(WHITE, COLORED_HIGHLIGHT);
  } else {
    entry.base.copy(partColor);
    entry.highlight.copy(HIGHLIGHT_COLOR);
  }
};

const highlighted = (node: Object3D) => {
  for (let current: Object3D | null = node; current; current = current.parent) {
    if (current.userData.highlighted) return true;
  }

  return false;
};

// A mounted part's own pair of materials, eased between the holo's colour and
// the highlight: `glow` runs from 0 to 1 and follows `target`.
type Fading = {
  mesh: Mesh;
  body: Material & { color: Color; emissive?: Color };
  // Its own colour, and the one it eases to when picked out.
  base: Color;
  highlight: Color;
  wire?: LineBasicMaterial;
  // The glow seen through the hull: coolers and drives sit inside it. Its own
  // layer, faded with the glow, so the part never jumps behind the hull.
  overlay: Mesh<Mesh["geometry"], MeshBasicMaterial>;
  glow: number;
  target: number;
};

const fading = new Map<Mesh, Fading>();

// A quarter of a second from one to the other.
const FADE_PER_SECOND = 4;

const OVERLAY_OPACITY = 0.45;

const applyGlow = (entry: Fading) => {
  // Eased at both ends rather than run at a constant rate.
  const glow = entry.glow * entry.glow * (3 - 2 * entry.glow);

  entry.body.color.copy(entry.base).lerp(entry.highlight, glow);
  if (props.hologram) {
    entry.body.emissive?.copy(entry.body.color).multiplyScalar(PART_EMISSIVE);
  }

  entry.overlay.material.color.copy(entry.highlight);
  entry.overlay.material.opacity = OVERLAY_OPACITY * glow;
  entry.overlay.visible = glow > 0;

  if (entry.wire) {
    entry.wire.color.copy(entry.base).lerp(entry.highlight, glow);
    entry.wire.opacity =
      PART_WIRE_OPACITY + (HIGHLIGHT_WIRE_OPACITY - PART_WIRE_OPACITY) * glow;
  }
};

const partWireMaterial = () => {
  const own = wireMaterial.clone();
  own.depthTest = false;

  return own;
};

// A part is drawn whole over the hull, inside it or not.
const partMaterial = () => {
  const own = material.clone() as Fading["body"];
  if (props.hologram) {
    own.opacity = PART_OPACITY;
    own.depthTest = false;
  }

  return own;
};

const disposeFading = (root: Object3D) => {
  root.traverse((node) => {
    const entry = fading.get(node as Mesh);
    if (!entry) return;

    entry.body.dispose();
    entry.wire?.dispose();
    entry.overlay.material.dispose();
    fading.delete(entry.mesh);
  });
};

const withinMounts = (node: Object3D) => {
  for (let current: Object3D | null = node; current; current = current.parent) {
    if (current === mountRoot) return true;
  }

  return false;
};

// Within a module's hull, rather than a part mounted on it: the nearest mount
// says which.
const withinHullMount = (node: Object3D) => {
  for (let current: Object3D | null = node; current; current = current.parent) {
    if (current === mountRoot) return false;
    if (current.userData.hull !== undefined) return !!current.userData.hull;
  }

  return false;
};

// A painted part keeps the materials it was exported with.
const withinTexturedMount = (node: Object3D) => {
  for (let current: Object3D | null = node; current; current = current.parent) {
    if (current.userData.textured) return true;
    if (current === mountRoot) return false;
  }

  return false;
};

const wireOf = (body: Mesh) =>
  body.children.find((child) => child.userData.wire) as
    | LineSegments<EdgesGeometry, LineBasicMaterial>
    | undefined;

const overlayFor = (body: Mesh) => {
  const overlay = new Mesh(
    body.geometry,
    new MeshBasicMaterial({
      color: HIGHLIGHT_COLOR,
      transparent: true,
      opacity: 0,
      depthTest: false,
      depthWrite: false,
      ...sides,
    }),
  );
  // Marked so a later walk leaves it alone.
  overlay.userData.overlay = true;
  overlay.renderOrder = RENDER_ORDER.overlay;
  overlay.visible = false;
  body.add(overlay);

  return overlay;
};

// Run again after the highlights change, so it only ever swaps in its own
// materials: a mounted part's originals belong to the holo cache.
const setMaterials = (scene: Group) => {
  const bodies: Mesh[] = [];
  const interiorHull: Mesh[] = [];

  scene.traverse((node) => {
    const mesh = node as Mesh;

    if (
      !mesh.isMesh ||
      mesh.userData.wire ||
      mesh.userData.overlay ||
      mesh.userData.depth
    ) {
      return;
    }
    if (withinTexturedMount(mesh)) return;

    if (!mesh.userData.shared) disposeOriginal(mesh.material);

    if (windowRefs.some((item) => node.name.toLowerCase().includes(item))) {
      mesh.material = windowMaterial;
      mesh.renderOrder = WINDOW_RENDER_ORDER;
    } else {
      bodies.push(mesh);
    }
  });

  for (const body of bodies) {
    const moduleHull = withinHullMount(body);
    const own = withinMounts(body) && !moduleHull;

    const lined =
      props.hologram &&
      (body.geometry.getAttribute("position")?.count ?? 0) <= EDGE_POINT_LIMIT;

    if (lined && !wireOf(body)) {
      const wire = new LineSegments(
        edgesFor(body.geometry),
        moduleHull ? moduleWireMaterial : wireMaterial,
      );
      wire.userData.wire = true;
      wire.renderOrder = moduleHull
        ? RENDER_ORDER.module
        : RENDER_ORDER.hullWire;
      body.add(wire);
    }

    if (moduleHull) {
      body.material = highlighted(body)
        ? moduleHighlightMaterial
        : moduleMaterial;
      body.renderOrder = RENDER_ORDER.module;
      continue;
    }

    if (!own) {
      body.material = material;

      if (
        props.hologram &&
        !body.children.some((child) => child.userData.depth)
      ) {
        const depth = new Mesh(body.geometry, depthMaterial);
        depth.userData.depth = true;
        body.add(depth);

        const interior = new Mesh(body.geometry, interiorMaterial);
        interior.userData.depth = true;
        interior.renderOrder = INTERIOR_RENDER_ORDER;
        body.add(interior);
        interiorHull.push(body);
      }

      continue;
    }

    let entry = fading.get(body);
    const target = highlighted(body) ? 1 : 0;

    if (!entry) {
      // A part built with its highlight already on shows it at once.
      entry = {
        mesh: body,
        body: partMaterial(),
        base: new Color(),
        highlight: new Color(),
        wire: props.hologram ? partWireMaterial() : undefined,
        overlay: overlayFor(body),
        glow: target,
        target,
      };
      fading.set(body, entry);
    }

    paintEntry(entry);
    applyGlow(entry);

    entry.target = target;
    body.material = entry.body;

    body.renderOrder = RENDER_ORDER.part;

    const wire = wireOf(body);
    if (wire && entry.wire) wire.material = entry.wire;
    if (wire) wire.renderOrder = RENDER_ORDER.partWire;
  }

  fitInteriorOpacity(interiorHull);

  invalidate();
};

const mixer = shallowRef<AnimationMixer>();

// Parts, a character or a paint loading after the model itself: the viewer
// shows it is still at work until the last of them lands.
let inFlight = 0;

const whileBusy = async <T>(work: Promise<T>) => {
  if (inFlight++ === 0) emit("busy", true);
  try {
    return await work;
  } finally {
    if (--inFlight === 0) emit("busy", false);
  }
};

const { onBeforeRender } = useLoop();

// A viewer drawing on demand draws a frame only when asked: for every change
// made here, and each step of a fade until it is done.
const { invalidate, camera, renderer, scene: stage } = useTres();

// Layers fading in and out, doors opening and closing.
const tweens = new Set<Tween>();

let materializing: Materialize | undefined;
let materializeElapsed = 0;

const endMaterialize = () => {
  if (!materializing) return;

  materializing.finish();
  materializing = undefined;
};

const startMaterialize = (scene: Group) => {
  endMaterialize();
  if (props.model.rig || prefersReducedMotion()) return;

  (renderer as WebGLRenderer).localClippingEnabled = true;
  materializeElapsed = 0;
  materializing = buildMaterialize(scene);
  stage.value.add(materializing.root);
  invalidate();
};

// Capped as a tween is: the first frames of a large ship take far longer than
// the rest, and would swallow the run.
const stepMaterialize = (delta: number) => {
  if (!materializing) return false;

  materializeElapsed += Math.min(delta, 1 / 30);
  if (materializeElapsed < MATERIALIZE_SECONDS) {
    materializing.update(materializeElapsed / MATERIALIZE_SECONDS);
  } else {
    endMaterialize();
  }

  return true;
};

onBeforeRender(({ delta }) => {
  mixer.value?.update(delta);

  let moving = stepMaterialize(delta);

  for (const tween of tweens) {
    if (stepTween(tween, delta)) moving = true;
  }

  for (const entry of fading.values()) {
    if (entry.glow === entry.target) continue;

    // Capped: drawing on demand, the first frame after a pause reports the
    // whole pause as its delta, and the fade would end in one step.
    const step = Math.min(delta, 1 / 30) * FADE_PER_SECOND;
    entry.glow =
      entry.target > entry.glow
        ? Math.min(entry.target, entry.glow + step)
        : Math.max(entry.target, entry.glow - step);
    applyGlow(entry);
    moving = true;
  }

  if (moving) invalidate();
});

const playAnimations = (scene: Group, animations: AnimationClip[]) => {
  mixer.value?.stopAllAction();
  mixer.value = undefined;

  if (!animations.length) return;

  mixer.value = new AnimationMixer(scene);

  animations.forEach((clip) => {
    mixer.value?.clipAction(clip).play();
  });

  // Into the first frame's pose before the scene is measured and centred: the
  // bind pose may have the gear or wings somewhere the animation never shows.
  mixer.value.update(0);
};

retainMountCache();

// Ends the retries in `setup`: a viewer gone mid-load stops asking.
let unmounted = false;

onUnmounted(() => {
  unmounted = true;
  endMaterialize();
  releaseMountCache();
  mixer.value?.stopAllAction();
  material.dispose();
  moduleMaterial.dispose();
  moduleHighlightMaterial.dispose();
  moduleWireMaterial.dispose();
  windowMaterial.dispose();
  wireMaterial.dispose();
  depthMaterial.dispose();
  interiorMaterial.dispose();
  // A paint still loading would land after this and never be freed.
  paintRequest += 1;
  paintMaps.forEach((map) => map.dispose());
  if (mountRoot) disposeFading(mountRoot);
  if (boxRoot) disposeBoxes(boxRoot);
  if (cargoRoot) disposeCargo(cargoRoot);
  if (doorTargets) disposeDoorTargets(doorTargets);
  unmarkDoors(doorMarks);
  unmarkBuiltIns(builtInMarks);
  if (pedestal) disposePedestal(pedestal);
  // The body model is cached for the next viewer: it gets its own head back.
  undressNeck?.();
  undressHead?.();
  if (character) disposeCharacter(character);
  if (readyCharacter) disposeCharacter(readyCharacter);
  fittedGeometries.forEach((geometry) => geometry.dispose());
});

const emit = defineEmits<{
  loaded: [size: Vector3, scene: Group];
  error: [error: unknown];
  progress: [loaded: number, total: number];
  mountSelect: [id: string];
  mountPoint: [id: string | undefined];
  boxPoint: [id: string | undefined];
  builtInPoint: [id: string | undefined];
  builtInSelect: [id: string];
  doorPoint: [id: string | undefined];
  doorSelect: [id: string];
  cargoPoint: [id: string | undefined];
  // The rig pieces and attachments left off the figure, by path: their mount
  // is not in the rig of the piece they hang from.
  unplaced: [paths: string[]];
  // The painted rig pieces and attachments drawn from their plain holo
  // instead, by path: they did not load.
  fellBack: [paths: string[]];
  // Loading parts, a character or a paint after the model itself.
  busy: [busy: boolean];
}>();

// This model's own, so progress and failures are not those of another model
// on the canvas.
const modelLoadingManager = new LoadingManager();

modelLoadingManager.onProgress = (_item, loaded, total) => {
  emit("progress", loaded, total);
};

// A texture packed into the file that did not load: the model still resolves,
// drawn without it. The file's own failure is the loader's rejection below,
// which says what went wrong rather than which URL.
modelLoadingManager.onError = (url) => {
  if (url === props.model.path) return;

  emit("error", new Error(`Holo texture failed to load: ${url}`));
};

const { state } = useLoader(GLTFLoader, props.model.path, {
  manager: modelLoadingManager,
  extensions: (loader) => {
    if (loader instanceof GLTFLoader) {
      prepareGltfLoader(loader);
    }
  },
  asyncOptions: {
    onError: (error) => emit("error", error),
  },
});

// The parts on the holo's ports, in the export's frame: added after the hull is
// centred, so the camera frames the ship alike whatever it carries, and
// replaced in place when the fitting changes.
let mountRoot: Group | undefined;

// Two quick swaps load in parallel; only the latest may land.
let mountsRequest = 0;

// Whether these parts landed; a newer request supersedes them otherwise.
const attachMounts = (scene: Group) => whileBusy(attachMountsNow(scene));

const attachMountsNow = async (scene: Group) => {
  const request = ++mountsRequest;
  const mounts = props.model.mounts;
  const next = mounts?.length ? await buildMounts(mounts) : undefined;

  if (request !== mountsRequest) return false;

  if (mountRoot) {
    scene.remove(mountRoot);
    disposeFading(mountRoot);
  }
  mountRoot = next;

  if (next) {
    // Built from the mounts as they were asked for; a highlight may have moved
    // while the parts loaded.
    applyHighlights(next, props.model.mounts ?? []);
    scene.add(next);
    setMaterials(next);
  }

  // A module's hull holds doors and built-in items of its own.
  placeDoors(scene);
  placeBuiltIns(scene);

  invalidate();

  return true;
};

// The renderer refreshes a skeleton only when it draws; measured before the
// first frame, a skinned figure would read as its bind pose.
const refreshSkeletons = (scene: Group) => {
  scene.updateMatrixWorld(true);
  scene.traverse((node) => {
    if ((node as SkinnedMesh).isSkinnedMesh) {
      (node as SkinnedMesh).skeleton.update();
    }
  });
};

// The game's own lights for the figure, in its frame.
let rigLights: Group | undefined;

const placeRigLights = (scene: Group) => {
  if (rigLights) scene.remove(rigLights);
  rigLights = undefined;

  const lights = props.model.rig?.lights ?? [];
  if (!lights.length) return;

  rigLights = buildRigLights(lights);
  scene.add(rigLights);
  invalidate();
};

// Boxes marking places on the ship, in the export's frame: added after the
// hull is centred, so the camera frames the ship alone.
let boxRoot: Group | undefined;

const layerShown = (layer: "boxes" | "cargo" | "builtIns") =>
  props.model.layers?.[layer] !== false;

// A layer's fade, kept across rebuilds: grids swapped while shown stay shown.
const layerTween = (apply: (amount: number) => void, shown: boolean): Tween => {
  const tween = {
    value: shown ? 1 : 0,
    target: shown ? 1 : 0,
    perSecond: 4,
    apply,
  };
  tweens.add(tween);

  return tween;
};

const boxReveal = layerTween((amount) => {
  if (!boxRoot) return;

  revealBoxes(boxRoot, props.model.boxes ?? [], amount);
}, layerShown("boxes"));

const placeBoxes = (scene: Group) => {
  if (boxRoot) {
    scene.remove(boxRoot);
    disposeBoxes(boxRoot);
  }

  const boxes = props.model.boxes ?? [];
  boxRoot = boxes.length ? buildBoxes(boxes) : undefined;
  if (boxRoot) {
    revealBoxes(boxRoot, boxes, boxReveal.value);
    scene.add(boxRoot);
  }

  invalidate();
};

// The cargo grids with the containers they take, in the export's frame.
let cargoRoot: Group | undefined;

const cargoReveal = layerTween((amount) => {
  if (cargoRoot) revealCargo(cargoRoot, amount);
}, layerShown("cargo"));

const placeCargo = (scene: Group) => {
  pointCargoGrid(undefined);
  if (cargoRoot) {
    scene.remove(cargoRoot);
    disposeCargo(cargoRoot);
  }

  const grids = props.model.cargoGrids ?? [];
  cargoRoot = grids.length ? buildCargo(grids) : undefined;
  if (cargoRoot) {
    revealCargo(cargoRoot, cargoReveal.value);
    scene.add(cargoRoot);
  }

  invalidate();
};

// The hull's own door parts, posed by how far each door stands open.
let boundDoors: BoundDoor[] = [];
let doorTargets: Group | undefined;
const doorMarks: DoorMarks = new Map();
const doorTweens = new Map<string, Tween>();

const placeDoors = (scene: Group) => {
  pointDoor(undefined);
  for (const bound of boundDoors) poseDoor(bound, 0);
  doorTweens.forEach((tween) => tweens.delete(tween));
  doorTweens.clear();
  if (doorTargets) {
    scene.remove(doorTargets);
    disposeDoorTargets(doorTargets);
  }
  unmarkDoors(doorMarks);

  const doors = props.model.doors ?? [];
  boundDoors = bindDoors(scene, doors);
  // Every door answers the pointer, one that cannot move as well: a ladder or
  // a canopy is still an entrance to point out.
  doorTargets =
    doors.length && props.model.doorTargets !== false
      ? buildDoorTargets(doors)
      : undefined;
  if (doorTargets) {
    scene.add(doorTargets);
    markDoors(scene, doors).forEach((list, id) => doorMarks.set(id, list));
    paintDoors();
  }

  for (const bound of boundDoors) {
    const tween: Tween = {
      value: 0,
      target: 0,
      perSecond: 1 / Math.max(bound.door.durationS, 0.1),
      apply: (amount) => poseDoor(bound, amount),
    };
    tweens.add(tween);
    doorTweens.set(bound.door.id, tween);
  }

  openDoors();
};

const openDoors = () => {
  const open = new Set(props.model.openDoors ?? []);

  doorTweens.forEach((tween, id) => retarget(tween, open.has(id) ? 1 : 0));
  invalidate();
};

// Items the hull keeps, tinted over the hull.
let builtInMarks: ReturnType<typeof markBuiltIns> = [];
let pointedBuiltIn: string | undefined;
let builtInAmount = layerShown("builtIns") ? 1 : 0;

const builtInReveal = layerTween((amount) => {
  builtInAmount = amount;
  paintBuiltIns(builtInMarks, amount, pointedBuiltIn);
}, layerShown("builtIns"));

const placeBuiltIns = (scene: Group) => {
  unmarkBuiltIns(builtInMarks);
  builtInMarks = markBuiltIns(scene, props.model.builtIns ?? []);
  paintBuiltIns(builtInMarks, builtInAmount, pointedBuiltIn);
  invalidate();
};

// Stands under a rigged figure; measured with it, so the camera frames both.
let pedestal: Group | undefined;

// Worn pieces skinned to the root's skeleton, bound to its bones under one
// group so a change of outfit swaps them in place.
let rigRoot: Group | undefined;
let rigRequest = 0;
let rigClips: AnimationClip[] = [];

// The character on the body: what it loaded, and how to put the body's own
// head and skin back.
let character: LoadedCharacter | undefined;
let undressHead: (() => void) | undefined;
let undressNeck: (() => void) | undefined;

// Hats moved onto the face for the figure as it is drawn now.
let fittedGeometries: BufferGeometry[] = [];

// A character loads in the background: a figure already shown keeps the
// character it had, and is dressed again once the new one is in. The same
// character on a changed outfit is kept: baking its head again would stall
// every change.
let characterLoading: string | undefined;
// How long a new figure is held back for its character, at most.
const CHARACTER_WAIT = 15_000;
// Settles once the figure is dressed in it: false when another dressing
// overtook that one.
let characterPending: Promise<boolean> | undefined;
let readyCharacter: LoadedCharacter | undefined;

const characterKey = (key: string) => `${key}|${!!props.model.textured}`;

const characterFor = (scene: Group) => {
  const wanted = props.model.rig?.character;
  if (!wanted) return undefined;

  const key = characterKey(wanted.key);
  for (const candidate of [character, readyCharacter]) {
    if (
      candidate &&
      characterKey(candidate.key) === key &&
      candidate.textured === !!props.model.textured
    ) {
      return candidate;
    }
  }

  if (characterLoading !== key) {
    characterLoading = key;
    const pending = whileBusy(
      loadCharacter(wanted, !!props.model.textured)
        .catch((error) => {
          console.warn("The character did not load", error);
          return undefined;
        })
        .then((loaded) => {
          if (characterLoading === key) characterLoading = undefined;
          if (!loaded) return true;

          const still = props.model.rig?.character;
          if (unmounted || !still || characterKey(still.key) !== key) {
            disposeCharacter(loaded);
            return false;
          }

          if (readyCharacter && readyCharacter !== character) {
            disposeCharacter(readyCharacter);
          }
          readyCharacter = loaded;
          return attachRig(scene);
        }),
    );
    characterPending = pending;
    const settle = () => {
      if (characterPending === pending) characterPending = undefined;
    };
    void pending.then(settle, settle);
  }

  // Until it is in, the one already on the figure stands in.
  return character;
};

// The body's own skinned parts, each with the region it covers: hidden under
// an undersuit or a helmet that hides the head.
const hideCovered = (scene: Group) => {
  const parts: SkinnedMesh[] = [];
  scene.traverse((node) => {
    const mesh = node as SkinnedMesh;
    if (mesh.isSkinnedMesh && !withinRig(mesh)) parts.push(mesh);
  });

  // The body's bind-pose height, its stored points being Z up.
  let height = 0;
  parts.forEach((part) => {
    if (/head|eyes|teeth/i.test(part.name)) return;
    part.geometry.computeBoundingBox();
    height = Math.max(height, part.geometry.boundingBox?.max.z ?? 0);
  });

  const hidden = new Set(props.model.rig?.hide ?? []);
  parts.forEach((part) => {
    part.userData.region ??= bodyRegion(part, height || 1);
    part.visible = !hidden.has(part.userData.region);
  });

  invalidate();
};

const withinRig = (node: Object3D) => {
  for (let current: Object3D | null = node; current; current = current.parent) {
    if (current === rigRoot) return true;
  }

  return false;
};

const pose = (scene: Group) => {
  // Its cached bindings and actions go with it, or every pose tried stays.
  mixer.value?.stopAllAction();
  mixer.value?.uncacheRoot(scene);
  mixer.value = undefined;

  const wanted = props.model.rig?.clip;
  const clip =
    rigClips.find((candidate) => candidate.name === wanted) ?? rigClips[0];
  if (!clip) return;

  mixer.value = new AnimationMixer(scene);
  mixer.value.clipAction(clip).play();
  mixer.value.update(0);
  refreshSkeletons(scene);
  invalidate();
};

// A rigid item's holo, turned into its bone's axes; its plain holo when the
// painted one does not load, and nothing when neither does.
const loadAttachment = async (attachment: RigAttachment) => {
  const load = (path: string) =>
    loadHolo(path).then((holo) => {
      // The holos and the rig share the export's frame, so a holo sits on
      // its bone as it is -- moved so its helper, where it has one, is the
      // point that meets the bone.
      const group = new Group();
      const item = cloneShared(holo);
      if (attachment.helper) {
        item.applyMatrix4(
          new Matrix4()
            .compose(
              new Vector3().fromArray(attachment.helper.position),
              new Quaternion().fromArray(attachment.helper.rotation),
              new Vector3(1, 1, 1),
            )
            .invert(),
        );
      }
      group.add(item);
      return group;
    });

  try {
    const group = await load(attachment.path);
    group.userData.textured = !!attachment.textured;
    return {
      group,
      path: attachment.path,
      bone: attachment.bone,
      from: attachment.from,
      textured: !!attachment.textured,
    };
  } catch (error) {
    if (!attachment.fallbackPath) {
      console.warn("An attached part did not load", error);
      return undefined;
    }
  }

  try {
    return {
      group: await load(attachment.fallbackPath),
      path: attachment.path,
      bone: attachment.bone,
      from: attachment.from,
      textured: false,
    };
  } catch (error) {
    console.warn("An attached part did not load", error);
    return undefined;
  }
};

// A worn piece's rig; its plain rig when the painted one does not load, and
// nothing when neither does.
const loadRigPiece = async (piece: RigPiece) => {
  try {
    return {
      scene: cloneRigPiece(await loadHolo(piece.path)),
      textured: !!piece.textured,
    };
  } catch (error) {
    if (!piece.fallbackPath) {
      console.warn("A rigged part did not load", error);
      return undefined;
    }
  }

  try {
    return {
      scene: cloneRigPiece(await loadHolo(piece.fallbackPath)),
      textured: false,
    };
  } catch (error) {
    console.warn("A rigged part did not load", error);
    return undefined;
  }
};

// Whether these pieces landed; a newer request supersedes them otherwise.
const attachRig = (scene: Group) => whileBusy(attachRigNow(scene));

const attachRigNow = async (scene: Group) => {
  const request = ++rigRequest;
  const rig = props.model.rig;
  if (!rig) return true;

  const [pieces, attachments, clips] = await Promise.all([
    Promise.all(rig.pieces.map(loadRigPiece)),
    Promise.all((rig.attachments ?? []).map(loadAttachment)),
    rig.animations
      ? loadClips(rig.animations).catch(() => [] as AnimationClip[])
      : Promise.resolve([] as AnimationClip[]),
  ]);

  if (request !== rigRequest) {
    return false;
  }

  const fellBack = [
    ...rig.pieces.filter(
      (piece, index) => piece.textured && pieces[index]?.textured === false,
    ),
    ...(rig.attachments ?? []).filter(
      (attachment, index) =>
        attachment.textured && attachments[index]?.textured === false,
    ),
  ].map((part) => part.path);
  if (fellBack.length) emit("fellBack", fellBack);

  if (rigRoot) {
    scene.remove(rigRoot);
    [
      ...(rigRoot.userData.attached as Object3D[]),
      ...(rigRoot.userData.grafted as Object3D[]),
    ].forEach((node) => node.removeFromParent());
  }

  undressNeck?.();
  undressNeck = undefined;
  undressHead?.();
  undressHead = undefined;
  const loadedCharacter = characterFor(scene);
  if (character && character !== loadedCharacter) disposeCharacter(character);
  if (readyCharacter === loadedCharacter) readyCharacter = undefined;
  character = loadedCharacter;

  fittedGeometries.forEach((geometry) => geometry.dispose());
  fittedGeometries = [];
  const fitted: BufferGeometry[] = [];

  if (character && rig.character) {
    const faceWrap = new Set(rig.character.faceWrap);
    pieces.forEach((piece, index) => {
      if (piece && faceWrap.has(rig.pieces[index]?.path ?? "")) {
        fitted.push(...fitPieceToFace(piece.scene, character!));
      }
    });
    fittedGeometries = fitted;
    undressHead = dressHead(scene, character, !!props.model.textured);
  }

  const bones = bonesByName(scene);
  const next = new Group();
  next.userData.grafted = [];
  next.userData.attached = [];
  const unplaced: string[] = [];
  const rims: Mesh[] = [];

  pieces.forEach((piece, index) => {
    if (!piece) return;

    const { meshes, grafted } = bindToBones(piece.scene, bones, {
      hangs: rig.pieces[index]?.hangs,
      from: rig.pieces[index]?.from,
      source: rig.pieces[index]?.path,
    });
    meshes.forEach((mesh) => {
      mesh.userData.textured = piece.textured;
    });
    if (rig.pieces[index]?.rim) rims.push(...meshes);
    if (meshes.length) next.add(...meshes);
    else if (rig.pieces[index]) unplaced.push(rig.pieces[index].path);
    next.userData.grafted.push(...grafted);
  });

  // The character's hair, brows, beard and piercings, on the body's own
  // skeleton like the pieces.
  character?.accessories.forEach((accessory) => {
    const { meshes, grafted } = bindToBones(cloneRigPiece(accessory), bones);
    if (meshes.length) next.add(...meshes);
    next.userData.grafted.push(...grafted);
  });

  // After the pieces: a holster or a weapon mount is a bone a piece brings,
  // and the map holds the outermost piece's copy of each.
  attachments.forEach((attachment) => {
    if (!attachment) return;

    const bone = bones.get(attachment.bone);
    if (
      !bone ||
      (attachment.from && bone.userData.source !== attachment.from)
    ) {
      unplaced.push(attachment.path);
      return;
    }

    bone.add(attachment.group);
    next.userData.attached.push(attachment.group);
    if (!attachment.textured) setMaterials(attachment.group);
  });

  scene.add(next);
  rigRoot = next;
  rigClips = clips;

  if (rig.collar) {
    undressNeck = dressNeck(scene, rig.collar === "hood", rims);
  }

  // On a painted body too: only the painted pieces keep their own materials.
  setMaterials(next);

  hideCovered(scene);
  pose(scene);
  emit("unplaced", unplaced);

  return true;
};

// The part under the pointer, looked for among the mounted parts alone: on a
// see-through hull the part shows through it, and a click on it should reach
// it rather than the hull in front.
const raycaster = new Raycaster();
const pointer = new Vector2();

const castFrom = (event: PointerEvent | MouseEvent, from: Camera) => {
  const rect = renderer.domElement.getBoundingClientRect();
  pointer.set(
    ((event.clientX - rect.left) / rect.width) * 2 - 1,
    -((event.clientY - rect.top) / rect.height) * 2 + 1,
  );
  raycaster.setFromCamera(pointer, from);
};

// A part under the pointer, or with `moduleHull`, a module's hull: that is
// asked last, so what the module holds answers before the module does.
const mountAt = (event: PointerEvent | MouseEvent, moduleHull = false) => {
  if (!mountRoot || !camera.value) return undefined;

  castFrom(event, camera.value);

  const hit = raycaster
    .intersectObject(mountRoot, true)
    .find(
      ({ object }) =>
        (object as Mesh).isMesh &&
        !object.userData.overlay &&
        object.visible &&
        withinHullMount(object) === moduleHull,
    );

  // A part with no slot of its own, a default gun on its mount, stands for
  // the slot it hangs from.
  for (let node = hit?.object ?? null; node; node = node.parent) {
    if (node.userData.mountId) return node.userData.mountId as string;
  }

  return undefined;
};

// The boxes are drawn through the hull, so one answers wherever it shows; the
// smallest under the pointer wins, as the one nested in a larger area.
const boxAt = (event: PointerEvent | MouseEvent) => {
  if (!boxRoot?.visible || !camera.value) return undefined;

  castFrom(event, camera.value);

  const hits = raycaster
    .intersectObjects(boxRoot.children, false)
    .map(({ object }) => object as Mesh<BoxGeometry>);

  hits.sort((a, b) => boxVolume(a) - boxVolume(b));

  return hits[0]?.userData.boxId as string | undefined;
};

// The built-in items show through the hull too, wherever they are tinted.
const builtInAt = (event: PointerEvent | MouseEvent) => {
  const marks = builtInMarks.filter((mark) => mark.visible);
  if (!marks.length || !camera.value) return undefined;

  castFrom(event, camera.value);

  return raycaster.intersectObjects(marks, false)[0]?.object.userData
    .builtInId as string | undefined;
};

const doorAt = (event: PointerEvent | MouseEvent) => {
  if (!doorTargets || !camera.value) return undefined;

  castFrom(event, camera.value);

  const hits = raycaster
    .intersectObjects(doorTargets.children, false)
    .map(({ object }) => object as Mesh<BoxGeometry>);

  hits.sort((a, b) => boxVolume(a) - boxVolume(b));

  return hits[0]?.userData.doorId as string | undefined;
};

const cargoAt = (event: PointerEvent | MouseEvent) => {
  if (!cargoRoot?.visible || !camera.value) return undefined;

  castFrom(event, camera.value);

  const hits = raycaster
    .intersectObjects(cargoTargets(cargoRoot), false)
    .map(({ object }) => object as Mesh<BoxGeometry>);

  hits.sort((a, b) => boxVolume(a) - boxVolume(b));

  return hits[0]?.userData.cargoGridId as string | undefined;
};

const boxVolume = (mesh: Mesh<BoxGeometry>) => {
  const { width, height, depth } = mesh.geometry.parameters;

  return width * height * depth;
};

let pointed: string | undefined;
let pointedBox: string | undefined;
let pointedDoor: string | undefined;
let pointedCargo: string | undefined;

const pointCargoGrid = (id: string | undefined) => {
  if (id === pointedCargo) return;

  pointedCargo = id;
  if (cargoRoot) pointCargo(cargoRoot, id);
  invalidate();
  emit("cargoPoint", id);
};

const pointBuiltIn = (id: string | undefined) => {
  if (id === pointedBuiltIn) return;

  pointedBuiltIn = id;
  paintBuiltIns(builtInMarks, builtInAmount, id);
  invalidate();
  emit("builtInPoint", id);
};

const paintDoors = () => {
  if (doorTargets) {
    const highlight = props.model.doorHighlight !== false;
    pointDoorTarget(
      doorTargets,
      highlight ? pointedDoor : undefined,
      doorMarks,
      highlight && !!props.model.doorsMarked,
    );
  }
  invalidate();
};

const pointDoor = (id: string | undefined) => {
  if (id === pointedDoor) return;

  pointedDoor = id;
  paintDoors();
  emit("doorPoint", id);
};

// What is under the pointer, pointed at: the part, item, door, cargo grid or
// servicing area the card names.
const pointAt = (event: PointerEvent | MouseEvent) => {
  const id = event.buttons ? undefined : mountAt(event);
  const builtInId = event.buttons || id ? undefined : builtInAt(event);
  const doorId = event.buttons || id || builtInId ? undefined : doorAt(event);
  const cargoId =
    event.buttons || id || builtInId || doorId ? undefined : cargoAt(event);
  const moduleId =
    event.buttons || id || builtInId || doorId || cargoId
      ? undefined
      : mountAt(event, true);
  const boxId =
    event.buttons || id || builtInId || doorId || cargoId || moduleId
      ? undefined
      : boxAt(event);

  renderer.domElement.style.cursor =
    id || builtInId || doorId || moduleId ? "pointer" : "";

  pointBuiltIn(builtInId);
  pointDoor(doorId);
  pointCargoGrid(cargoId);

  if (boxId !== pointedBox) {
    pointedBox = boxId;
    emit("boxPoint", boxId);
  }

  const mountId = id ?? moduleId;
  if (mountId === pointed) return;

  pointed = mountId;
  emit("mountPoint", mountId);
};

const clearPointed = () => {
  renderer.domElement.style.cursor = "";

  pointBuiltIn(undefined);
  pointDoor(undefined);
  pointCargoGrid(undefined);

  if (pointedBox) {
    pointedBox = undefined;
    emit("boxPoint", undefined);
  }

  if (!pointed) return;

  pointed = undefined;
  emit("mountPoint", undefined);
};

// A drag turns the holo; only a press released where it began is a click.
const DRAG_TOLERANCE = 4;
let pressedAt: [number, number] | undefined;
let pressedByTouch = false;

const dragged = (event: PointerEvent | MouseEvent) =>
  !pressedAt ||
  Math.hypot(event.clientX - pressedAt[0], event.clientY - pressedAt[1]) >
    DRAG_TOLERANCE;

// A finger has no hover: lifting it leaves the canvas, and moving it turns the
// holo, which takes what was pointed out of place. A tap points instead, and
// what it pointed at stays until the next tap or drag.
const onPointerMove = (event: PointerEvent) => {
  if (event.pointerType !== "touch") {
    pointAt(event);
    return;
  }

  if (event.buttons && dragged(event)) clearPointed();
};

const onPointerLeave = (event: PointerEvent) => {
  if (event.pointerType === "touch") return;

  clearPointed();
};

const onPointerDown = (event: PointerEvent) => {
  pressedAt = [event.clientX, event.clientY];
  pressedByTouch = event.pointerType === "touch";
};

const onClick = (event: MouseEvent) => {
  if (dragged(event)) return;

  // Read before the tap points, which would make it what was pointed.
  const before: Pointed = {
    mount: pointed,
    builtIn: pointedBuiltIn,
    door: pointedDoor,
  };
  const acts = (kind: TapKind, id: string) =>
    tapActs(pressedByTouch, kind, id, before);

  if (pressedByTouch) pointAt(event);

  const id = mountAt(event);
  if (id) {
    if (acts("mount", id)) emit("mountSelect", id);
    return;
  }

  const builtInId = builtInAt(event);
  if (builtInId) {
    if (acts("builtIn", builtInId)) emit("builtInSelect", builtInId);
    return;
  }

  const doorId = doorAt(event);
  if (doorId) {
    if (acts("door", doorId)) emit("doorSelect", doorId);
    return;
  }

  const moduleId = mountAt(event, true);
  if (moduleId && acts("mount", moduleId)) emit("mountSelect", moduleId);
};

if (props.pickable) {
  const canvas = renderer.domElement;
  canvas.addEventListener("pointermove", onPointerMove);
  canvas.addEventListener("pointerleave", onPointerLeave);
  canvas.addEventListener("pointerdown", onPointerDown);
  canvas.addEventListener("click", onClick);

  onUnmounted(() => {
    canvas.removeEventListener("pointermove", onPointerMove);
    canvas.removeEventListener("pointerleave", onPointerLeave);
    canvas.removeEventListener("pointerdown", onPointerDown);
    canvas.removeEventListener("click", onClick);
    canvas.style.cursor = "";
  });
}

// The export's own paint, kept to switch back to.
type OwnPaint = {
  map: Texture | null;
  orm: Texture | null;
  roughness: number;
  metalness: number;
};

// A material's own maps under a paint. Not in userData, which three copies
// through JSON when it clones a material: the copy would come back as plain
// objects where textures belong.
const ownPaints = new WeakMap<Material, OwnPaint>();

let paintMaps: Texture[] = [];
let paintRequest = 0;

const loadPaintMap = (url?: string) =>
  url
    ? new TextureLoader(extrasLoadingManager)
        .loadAsync(url)
        .catch(() => undefined)
    : Promise.resolve(undefined);

const applyPaint = (scene: Group) => whileBusy(applyPaintNow(scene));

const applyPaintNow = async (scene: Group) => {
  const request = ++paintRequest;
  const [map, loadedOrm, loadedStencil] = await Promise.all([
    loadPaintMap(props.model.paint),
    loadPaintMap(props.model.paint && props.model.paintOrm),
    loadPaintMap(props.model.paint && props.model.paintStencil),
  ]);

  // Only with their own base colour: a metal paint's ORM under another paint's
  // colours would turn the wrong parts to metal, and its artwork would sit on
  // the wrong paint.
  const orm = map ? loadedOrm : undefined;
  const stencil = map ? loadedStencil : undefined;
  if (!orm) loadedOrm?.dispose();
  if (!stencil) loadedStencil?.dispose();

  if (request !== paintRequest) {
    map?.dispose();
    orm?.dispose();
    stencil?.dispose();
    return;
  }

  applyStencilMap(scene, stencil);

  partMaterials(scene, BODY_SUFFIX).forEach((bodyMaterial) => {
    let own = ownPaints.get(bodyMaterial);
    if (!own) {
      own = {
        map: bodyMaterial.map,
        orm: bodyMaterial.roughnessMap,
        roughness: bodyMaterial.roughness,
        metalness: bodyMaterial.metalness,
      };
      ownPaints.set(bodyMaterial, own);
    }

    if (map) preparePaintMap(map, own.map, SRGBColorSpace);
    if (orm) preparePaintMap(orm, own.map, NoColorSpace);

    bodyMaterial.map = map ?? own.map;
    bodyMaterial.roughnessMap = orm ?? own.orm;
    bodyMaterial.metalnessMap = orm ?? own.orm;
    // Factors of 1, so the maps alone decide.
    bodyMaterial.roughness = orm ? 1 : own.roughness;
    bodyMaterial.metalness = orm ? 1 : own.metalness;
    bodyMaterial.needsUpdate = true;
  });

  paintMaps.forEach((paintMap) => paintMap.dispose());
  paintMaps = [map, orm, stencil].filter((paintMap) => paintMap !== undefined);

  invalidate();
};

const setup = async (scene: Group, animations: AnimationClip[]) => {
  keepRestPose(scene);
  if (props.model.textured) {
    playAnimations(scene, animations);
    if (props.model.paint) void applyPaint(scene);
  } else {
    setMaterials(scene);
  }

  // Parts in one shared frame, a figure dressed from its pieces, are framed
  // and centred together: the root alone may be any one of them.
  if (props.model.rig) {
    // Shown once it is dressed and posed, rather than bare in its bind pose
    // while the pieces and clips load.
    scene.visible = false;
    try {
      scene.traverse((node) => {
        // Posed away from the bind pose, the stored bounds no longer hold.
        if ((node as Mesh).isMesh) node.frustumCulled = false;
      });
      while (!unmounted && !(await attachRig(scene)));
      // First shown wearing its character, never the body's own head for a
      // moment: only a character that does not load, or not in time, leaves
      // that one on.
      await awaitCharacter({
        pending: () => characterPending,
        redress: async () => {
          while (!unmounted && !(await attachRig(scene)));
        },
        stopped: () => unmounted,
        timeout: CHARACTER_WAIT,
      });

      placeRigLights(scene);

      if (props.model.rig.pedestal && !pedestal) {
        pedestal = buildPedestal(
          new Box3().setFromObject(scene, true),
          props.color,
        );
        pedestal.visible = !props.fullscreen;
        scene.add(pedestal);
      }
    } finally {
      scene.visible = true;
    }
  }

  // Asked again until the parts it frames are the ones that landed: a fitting
  // changed while they loaded would leave it framing the root alone.
  if (props.model.frameMounts) {
    while (!unmounted && !(await attachMounts(scene)));
  }

  // A skinned figure is measured where its bones put it: its stored
  // positions are the bind pose, in the export's own frame.
  const precise = !!props.model.rig;
  const box = new Box3().setFromObject(scene, precise);
  const size = box.getSize(new Vector3());

  if (props.onGrid && props.model.length) {
    const scale = gridScale(size, props.model.length);
    scene.scale.setScalar(scale);
    size.multiplyScalar(scale);
  }

  scene.updateMatrixWorld(true);
  const scaledBox = new Box3().setFromObject(scene, precise);
  const center = scaledBox.getCenter(new Vector3());
  scene.position.sub(center);

  if (props.offsetModel?.length) {
    scene.position.y += props.offsetModel.length;
  }

  if (props.model.rig) refreshSkeletons(scene);

  emit("loaded", size, scene);

  if (!props.model.frameMounts) void attachMounts(scene);
  placeBoxes(scene);
  placeCargo(scene);
  placeDoors(scene);
  placeBuiltIns(scene);

  startMaterialize(scene);
};

watch(
  () => state.value,
  () => {
    if (state.value) {
      void setup(state.value.scene, state.value.animations);
    }
  },
);

// By content: a fitting recomputed into an equal tree is not a swap.
watch(
  () => mountsLayoutKey(props.model.mounts),
  () => {
    if (state.value) void attachMounts(state.value.scene);
  },
);

watch(
  () => boxesLayoutKey(props.model.boxes),
  () => {
    if (state.value) placeBoxes(state.value.scene);
  },
);

watch(
  () => cargoLayoutKey(props.model.cargoGrids),
  () => {
    if (state.value) placeCargo(state.value.scene);
  },
);

watch(
  () => doorsLayoutKey(props.model.doors),
  () => {
    if (state.value) placeDoors(state.value.scene);
  },
);

watch(
  () => (props.model.openDoors ?? []).join(","),
  () => openDoors(),
);

watch(
  () => !!props.model.doorsMarked,
  () => paintDoors(),
);

watch(
  () => props.model.doorTargets !== false,
  () => {
    if (state.value) placeDoors(state.value.scene);
  },
);

watch(
  () => builtInsKey(props.model.builtIns),
  () => {
    if (state.value) placeBuiltIns(state.value.scene);
  },
);

watch(
  () =>
    [layerShown("boxes"), layerShown("cargo"), layerShown("builtIns")].join(),
  () => {
    retarget(boxReveal, layerShown("boxes") ? 1 : 0);
    retarget(cargoReveal, layerShown("cargo") ? 1 : 0);
    retarget(builtInReveal, layerShown("builtIns") ? 1 : 0);
    invalidate();
  },
);

watch(
  () => boxesHighlightKey(props.model.boxes),
  () => {
    if (!boxRoot) return;

    applyBoxHighlights(boxRoot, props.model.boxes ?? []);
    invalidate();
  },
);

watch(
  () => rigLayoutKey(props.model.rig),
  () => {
    if (state.value) void attachRig(state.value.scene);
  },
);

watch(
  () => (props.model.rig?.hide ?? []).join(","),
  () => {
    if (state.value && rigRoot) hideCovered(state.value.scene);
  },
);

watch(
  () => props.model.rig?.clip,
  () => {
    if (state.value && rigRoot) pose(state.value.scene);
  },
);

watch(
  () => props.fullscreen,
  (fullscreen) => {
    if (!pedestal) return;

    pedestal.visible = !fullscreen;
    invalidate();
  },
);

watch(
  () => rigLightsKey(props.model.rig),
  () => {
    if (state.value && props.model.rig) placeRigLights(state.value.scene);
  },
);

// A highlight only repaints the parts already there.
watch(
  () => mountsHighlightKey(props.model.mounts),
  () => {
    if (!mountRoot) return;

    applyHighlights(mountRoot, props.model.mounts ?? []);
    setMaterials(mountRoot);
  },
);

// By value: an array built afresh on every read would fire on any change of
// the model, and re-paint a figure that has no paint at all.
watch(
  () =>
    [props.model.paint, props.model.paintOrm, props.model.paintStencil].join(
      "|",
    ),
  () => {
    if (state.value && props.model.textured) void applyPaint(state.value.scene);
  },
);

watch(
  () => props.color,
  (color) => {
    material.color.set(color);
    updateHullGlow();
    wireMaterial.color.set(color);
    interiorMaterial.color.set(color);
    updatePartColor();
    fading.forEach((entry) => {
      paintEntry(entry);
      applyGlow(entry);
    });
  },
);
</script>

<template>
  <primitive v-if="state" :object="state.scene" />
</template>
