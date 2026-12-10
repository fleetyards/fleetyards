<!-- eslint-disable import/no-self-import -->
<script lang="ts">
export default {
  name: "HoloViewer",
};
</script>

<script lang="ts" setup>
import Loader from "@/shared/components/Loader/index.vue";
import BtnGroup from "@/shared/components/base/BtnGroup/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import AppModalCloseBtn from "@/shared/components/AppModal/CloseBtn/index.vue";
import BtnDropdown from "@/shared/components/base/BtnDropdown/index.vue";
import {
  ACESFilmicToneMapping,
  type Camera,
  type Group,
  Box3,
  type Mesh,
  NeutralToneMapping,
  type Object3D,
  type PerspectiveCamera,
  type SkinnedMesh,
  Sphere,
  Vector3,
  type Scene,
  type WebGLRenderer,
} from "three";
import { useI18n } from "@/shared/composables/useI18n";

import { TresCanvas } from "@tresjs/core";
import { useResizeObserver, useDebounceFn, until } from "@vueuse/core";
import WebglFallback from "@/shared/components/WebglFallback/index.vue";
import { useWebglSupport } from "@/shared/composables/useWebglSupport";
import { isLowPowerDevice } from "@/shared/composables/useLowPowerDevice";
import { OrbitControls, TransformControls, Grid, Stars } from "@tresjs/cientos";
import Model from "./Model/index.vue";
import RoomLighting from "./RoomLighting/index.vue";
import Skybox from "./Skybox/index.vue";
import pyroSky from "@/images/skyboxes/pyro_sky_4k.webp";
import nyxSky from "@/images/skyboxes/nyx_sky_4k.webp";
import stantonNebula from "@/images/skyboxes/stanton_nebula_spherical_2k.webp";
import crusaderNebula from "@/images/skyboxes/stanton_crusader_nebula_2k.webp";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { useLowPowerDevice } from "@/shared/composables/useLowPowerDevice";
import { LOW_POWER_HOLO_SIZE_LIMIT } from "@/shared/components/HoloViewer/limits";
import { dracoErrorMessage } from "@/shared/components/HoloViewer/dracoLoader";
import { reportError } from "@/shared/plugins/Appsignal";
import {
  clearFrame,
  type HoloFrameInsets,
} from "@/shared/components/HoloViewer/frameInsets";
import {
  type HoloMount,
  mountsSize,
  mountsTextured,
} from "@/shared/components/HoloViewer/mounts";
import {
  type HoloRig,
  rigSize,
  rigTextured,
} from "@/shared/components/HoloViewer/rig";
import {
  BACKDROP_RADIUS,
  backdropScale,
  buildBackdrop,
  disposeBackdrop,
} from "@/shared/components/HoloViewer/backdrop";
import {
  type PortraitOptions,
  renderPortrait,
} from "@/shared/components/HoloViewer/portrait";
import type { HoloBox } from "@/shared/components/HoloViewer/boxes";
import type { HoloCargoGrid } from "@/shared/components/HoloViewer/cargo";
import type { HoloDoor } from "@/shared/components/HoloViewer/doors";
import type { HoloBuiltIn } from "@/shared/components/HoloViewer/builtIns";

// Which overlays show; each does unless turned off. Shown and hidden by
// fading, never at once.
export type HoloLayers = {
  boxes?: boolean;
  cargo?: boolean;
  builtIns?: boolean;
};

export type HoloModel = {
  path: string;
  length?: number;
  // Bytes, where the file is known: a phone asks before loading a large one.
  size?: number;
  // Painted and animated: drawn with its own materials, not the holo's.
  textured?: boolean;
  // A textured holo's paint: the base-colour map its body is drawn with in
  // place of the export's own, the occlusion/roughness/metallic map that goes
  // with it, and the stencil sheet of a paint with artwork of its own.
  paint?: string;
  paintOrm?: string;
  paintStencil?: string;
  // Parts drawn on the holo's ports, in its own frame.
  mounts?: HoloMount[];
  // Boxes drawn through the holo, in its own frame.
  boxes?: HoloBox[];
  // Cargo grids drawn through the holo, filled with containers.
  cargoGrids?: HoloCargoGrid[];
  // The holo's doors, drawn closed, and those of them standing open.
  doors?: HoloDoor[];
  openDoors?: string[];
  // Doors answer the pointer, and the one it rests on is drawn as a box; each
  // on unless turned off.
  doorTargets?: boolean;
  doorHighlight?: boolean;
  // Every door lit up at once, not only the pointed one.
  doorsMarked?: boolean;
  // Items the holo keeps that are picked out on it, answering the pointer.
  builtIns?: HoloBuiltIn[];
  layers?: HoloLayers;
  // Framed and centred with its parts rather than on its own: a figure whose
  // pieces all share one frame.
  frameMounts?: boolean;
  // A rigged body: worn pieces bound to its skeleton and posed by a clip.
  rig?: HoloRig;
  // Drawn in its place when it does not load: the lite export of a textured
  // holo too large to decode, with the paint maps that fit that export's atlas.
  fallback?: HoloModelFallback;
};

export type HoloModelFallback = Pick<
  HoloModel,
  "path" | "size" | "paint" | "paintOrm" | "paintStencil"
>;

type Props = {
  models: HoloModel[];
  colored?: boolean;
  controllable?: boolean;
  autoRotate?: boolean;
  inline?: boolean;
  fullscreen?: boolean;
  grid?: boolean;
  // Offer the backdrops to pick from: the full screen viewer's.
  backgrounds?: boolean;
  zoomable?: boolean;
  panable?: boolean;
  // Where the camera starts around the model, in degrees from +Z. Holos keep
  // the game's entity frame, a ship's nose towards -Z, so the default starts
  // on its side.
  azimuth?: number;
  // The side the distance is fitted from, in the same degrees, when the camera
  // starts somewhere else: a stage that opens on the ship from an angle can
  // keep the zoom it has seen side on.
  framingAzimuth?: number;
  // How far above the model the camera starts, in degrees, raised along its
  // orbit: unlike `elevation`, it keeps the camera as far from the model as
  // the fit put it, so looking down does not zoom out.
  orbitElevation?: number;
  // How far above the model the camera starts, in degrees. Without it the
  // camera stays low, under a cap that keeps every holo framed alike.
  elevation?: number;
  // Framed so the whole model is in view whatever its shape and the frame's:
  // its bounding sphere fitted to both fields of view, from the elevation's
  // direction.
  contain?: boolean;
  // See-through, with the mesh's wireframe drawn over it.
  hologram?: boolean;
  // Drawn only when something changes rather than every frame, for a holo
  // that mostly stands still. Set once: the renderer cannot switch modes once
  // it runs.
  onDemand?: boolean;
  // Mounted parts answer the pointer: hovered and clicked by their mount's id.
  pickable?: boolean;
  // Turned only about its upright axis, without zoom, until shown full
  // screen, where it orbits freely.
  turntable?: boolean;
  // Room left around a contained model, as a factor of its fitted distance.
  containPadding?: number;
  // How far other things laid over the frame reach into it from each edge, in
  // pixels: a contained model is fitted into the rest and centred there. Full
  // screen, nothing covers it.
  containInsets?: HoloFrameInsets;
  // Contained so that it stays in frame however it is turned, not only from
  // the angle it starts at.
  containAnyAngle?: boolean;
  // Where a model contained at any angle sits when the frame is wider than it
  // needs: in the middle, or against the right edge.
  containAlign?: "center" | "end";
  // Stood in a lit room with a glossy floor rather than in an empty frame.
  backdrop?: boolean;
  // Its buttons show only in full screen.
  fullscreenActions?: boolean;
  // Fills the screen without being in full screen itself: a full screen modal.
  edgeToEdge?: boolean;
  // Every button but the turn in one menu, for a frame a row of them would
  // cross. Full screen has the room and keeps the row.
  collapseActions?: boolean;
  // The model builds up from nose to tail as it first shows.
  materialize?: boolean;
};

const props = withDefaults(defineProps<Props>(), {
  colored: false,
  controllable: true,
  autoRotate: true,
  inline: false,
  fullscreen: false,
  grid: false,
  backgrounds: false,
  panable: false,
  zoomable: false,
  azimuth: -90,
  framingAzimuth: undefined,
  orbitElevation: undefined,
  elevation: undefined,
  contain: false,
  hologram: false,
  onDemand: false,
  pickable: false,
  turntable: false,
  containPadding: 1.35,
  containInsets: undefined,
  containAnyAngle: false,
  containAlign: "center",
  backdrop: false,
  fullscreenActions: false,
  edgeToEdge: false,
  collapseActions: false,
  materialize: false,
});

// Nothing will be drawn: no WebGL, or a holo that would not load. A caller with
// a picture to show instead can switch to it.
// `loaded` once a model is on screen, for a caller holding a picture until then.
const emit = defineEmits<{
  // By the path of the model that failed, as the caller gave it.
  unavailable: [path?: string];
  loaded: [];
  mountSelect: [id: string];
  mountPoint: [id: string | undefined];
  // A box under the pointer, where no part is: by its id.
  boxPoint: [id: string | undefined];
  builtInPoint: [id: string | undefined];
  builtInSelect: [id: string];
  doorPoint: [id: string | undefined];
  doorSelect: [id: string];
  cargoPoint: [id: string | undefined];
  unplaced: [paths: string[]];
  fellBack: [paths: string[]];
}>();

const { displayAlert } = useAppNotifications();

const lowPower = useLowPowerDevice();

const { webglSupported } = useWebglSupport();

// What was agreed to, in bytes: anything up to it -- the other pose of the same
// ship, usually -- loads without asking again, and anything larger asks anew.
const confirmedSize = ref(0);

// Drawn with its own colours, which the tone mapping keeps as they are rather
// than pushing the dark ones towards black.
const textured = computed(() =>
  props.models.some(
    (model) =>
      model.textured || mountsTextured(model.mounts) || rigTextured(model.rig),
  ),
);

// A rigged figure that brings the game's own lights is lit by them alone,
// over a small ambient term.
const ownLighting = computed(() =>
  props.models.some((model) => !!model.rig?.lights?.length),
);

const totalSize = computed(() =>
  props.models.reduce(
    (sum, model) =>
      sum + (model.size ?? 0) + mountsSize(model.mounts) + rigSize(model.rig),
    0,
  ),
);

const awaitingConfirmation = computed(
  () =>
    lowPower.value &&
    totalSize.value > LOW_POWER_HOLO_SIZE_LIMIT &&
    totalSize.value > confirmedSize.value,
);

const totalSizeMb = computed(() => Math.round(totalSize.value / 1_000_000));

watch(
  webglSupported,
  (supported) => {
    if (!supported) emit("unavailable");
  },
  { immediate: true },
);

const dpr = computed(() =>
  lowPower.value
    ? Math.min(window.devicePixelRatio, 1.5)
    : window.devicePixelRatio,
);

const powerPreference = computed<WebGLPowerPreference>(() =>
  lowPower.value ? "low-power" : "default",
);

const internalFullscreen = ref(props.fullscreen);

const turntableLocked = computed(
  () => props.turntable && !internalFullscreen.value,
);

// Level with the camera's starting height, so the turntable keeps the view
// it opened on.
const turntablePolar = computed(
  () => Math.PI / 2 - ((props.elevation ?? 0) * Math.PI) / 180,
);

// A room has a floor: the camera stops level with the model's centre, above
// it, rather than orbiting under to where neither floor nor room draws.
const FLOOR_POLAR = Math.PI / 2;

const TURNTABLE_SIDES = 16;

const enableFullscreen = () => {
  internalFullscreen.value = true;
};

const disableFullscreen = () => {
  internalFullscreen.value = false;

  // Panned only full screen: back from it, the model is centred again.
  if (!props.panable && liveControls?.target) {
    liveControls.target.set(0, 0, 0);
    liveControls.update?.();
  }

  // A turntable has no zoom of its own: back from full screen, it returns
  // to the framing it opened on rather than wherever full screen left it.
  // The pose is put at full screen's fit, which the refit as the frame
  // shrinks back scales down from.
  if (props.turntable) {
    const ratio = poseDistance ? fitDistance.value / poseDistance : 1;
    cameraPosition.value = cameraPosition.value.map(
      (axis) => axis * ratio,
    ) as typeof cameraPosition.value;
    poseDistance = fitDistance.value;
  }
};

const closeOnEscape = (event: KeyboardEvent) => {
  if (event.key === "Escape") disableFullscreen();
};

// Immediate, so a viewer that opens full screen listens from the start.
watch(
  internalFullscreen,
  (fullscreen) => {
    if (fullscreen) {
      window.addEventListener("keydown", closeOnEscape);
    } else {
      window.removeEventListener("keydown", closeOnEscape);
    }
  },
  { immediate: true },
);

onUnmounted(() => window.removeEventListener("keydown", closeOnEscape));

// Kept out of the model's scene, so framing measures the figure alone.
const backdrop = shallowRef<Group>();

// Full screen, a staged model is shown as a ship or an item is: on a
// background of its own choosing, free to turn and move all round.
const staged = computed(() => props.backdrop && !internalFullscreen.value);

const offersBackgrounds = computed(
  () => props.backgrounds || (props.backdrop && internalFullscreen.value),
);

// The room grown to the model alone; see `roomScale` for the camera's part.
const modelRoomScale = ref(1);

// The model arrives centred on the origin, so its feet are half its height
// below.
const placeBackdrop = (size: Vector3) => {
  if (!props.backdrop) return;

  if (backdrop.value) disposeBackdrop(backdrop.value);
  modelRoomScale.value = backdropScale(size);
  backdrop.value = buildBackdrop(-size.y / 2, {
    reflective: !lowPower.value,
  });
  backdrop.value.scale.setScalar(roomScale.value);
};

onUnmounted(() => {
  if (backdrop.value) disposeBackdrop(backdrop.value);
});

const { t } = useI18n();

const holoViewer = ref<HTMLElement>();

const modelColor = ref("#428bca");

const autoRotateSpeed = 0.5;

const loading = ref(false);

// The model is loaded, but parts, a character or a paint are still coming in.
const busy = ref(false);

const progress = ref(0);

const debug = ref(false);

const internalAutoRotate = ref(props.autoRotate);

const zoom = ref(props.zoomable);

watch(
  () => props.zoomable,
  (zoomable) => {
    zoom.value = zoomable;
  },
);

const color = ref(false);

const autoRotateTooltip = computed(() => {
  if (internalAutoRotate.value) {
    return t("actions.holoViewer.autoRotate.disable");
  }

  return t("actions.holoViewer.autoRotate.enable");
});

const actionsCollapsed = computed(
  () => props.collapseActions && !internalFullscreen.value,
);

const zoomTooltip = computed(() => {
  if (zoom.value) {
    return t("actions.holoViewer.zoom.disable");
  }

  return t("actions.holoViewer.zoom.enable");
});

const colorTooltip = computed(() => {
  if (color.value) {
    return t("actions.holoViewer.color.disable");
  }

  return t("actions.holoViewer.color.enable");
});

onMounted(() => {
  loading.value = true;
  progress.value = 0;
});

// A swapped path is a fresh download -- the ship page switching between the
// flying and the landed holo is the everyday case -- and the old mesh stays on
// screen while it runs. Without this the viewer sat there looking finished, with
// the progress bar still reading 100% from the file before it.
watch(
  () => props.models.map((model) => model.path).join(","),
  () => {
    loading.value = true;
    progress.value = 0;
  },
);

const toggleZoom = () => {
  zoom.value = !zoom.value;
};

const BACKGROUNDS = [
  "dark",
  "space",
  "stanton",
  "crusader",
  "pyro",
  "nyx",
] as const;

type Background = (typeof BACKGROUNDS)[number];

const BACKGROUND_ICONS: Record<Background, string> = {
  dark: "fa-light fa-moon",
  space: "fa-light fa-stars",
  stanton: "fa-light fa-galaxy",
  crusader: "fa-light fa-planet-moon",
  pyro: "fa-light fa-fire",
  nyx: "fa-light fa-cloud-moon",
};

// Panoramas from the game's own skies, which give ./sky.ts its shapes and
// colours. Pyro's and Nyx's are the systems' skies as the game draws them,
// Pyro's gas at the opacity the game lays it over the stars with.
const SKYBOXES: Partial<Record<Background, { src: string; opacity: number }>> =
  {
    stanton: { src: stantonNebula, opacity: 1 },
    crusader: { src: crusaderNebula, opacity: 1 },
    pyro: { src: pyroSky, opacity: 0.6 },
    nyx: { src: nyxSky, opacity: 1 },
  };

const background = ref<Background>("dark");

const backgroundName = (name: Background) =>
  t(`labels.holoViewer.background.${name}`);

const skybox = computed(() =>
  offersBackgrounds.value ? SKYBOXES[background.value] : undefined,
);

// Hidden only: the model stays scaled and set down as it is on the grid.
const gridVisible = ref(true);

const gridTooltip = computed(() =>
  gridVisible.value
    ? t("actions.holoViewer.grid.disable")
    : t("actions.holoViewer.grid.enable"),
);

const toggleGrid = () => {
  gridVisible.value = !gridVisible.value;
};

const toggleColor = () => {
  color.value = !color.value;
};

const toggleAutoRotate = () => {
  internalAutoRotate.value = !internalAutoRotate.value;
};

// Kept by the resize observer: a computed reading the element's size directly
// caches whatever the frame measured first, often before the page around it
// has finished loading.
const frameSize = ref({ width: 0, height: 0 });

const frameMeasured = computed(
  () => !!frameSize.value.width && !!frameSize.value.height,
);

const innerWidth = computed(() => {
  if (!internalFullscreen.value && frameMeasured.value) {
    return frameSize.value.width;
  }

  return window.innerWidth;
});

const innerHeight = computed(() => {
  if (!internalFullscreen.value && frameMeasured.value) {
    return frameSize.value.height;
  }

  return window.innerHeight;
});

const cameraPosition = ref<[x: number, y: number, z: number]>([100, 100, 100]);
const lightPosition = ref<[x: number, y: number, z: number]>([100, 100, 100]);

// The renderer's mode, fixed as it mounts: switched while running from on
// demand to always, it never draws again.
const renderMode = props.onDemand ? "on-demand" : "always";

const canvas = ref<{
  context?: { renderer?: { invalidate: () => void } };
}>();

// The camera as the controls left it, so a refit can keep the view.
let liveCamera: PerspectiveCamera | undefined;

const camera = shallowRef<PerspectiveCamera>();

type Controls = { object: Camera; target?: Vector3; update?: () => void };

let liveControls: Controls | undefined;

// The orbit controls move the camera without asking for a frame. Each change
// asks for the next one, so a drag, its easing out and an auto-rotation all
// keep drawing, and a camera at rest draws nothing.
const handleControlsChange = (controls: Controls) => {
  liveControls = controls;
  liveCamera = (controls.object as PerspectiveCamera).isPerspectiveCamera
    ? (controls.object as PerspectiveCamera)
    : undefined;

  const { x, y, z } = controls.object.position;
  lightPosition.value = [x, y, z];

  const camera = controls.object as PerspectiveCamera;
  const near = nearPlaneFor(camera.position.length());
  if (camera.isPerspectiveCamera && camera.near !== near) {
    camera.near = near;
    camera.updateProjectionMatrix();
  }

  canvas.value?.context?.renderer?.invalidate();
};

const fitDistance = ref(100);

// The fit the pose was set for.
let poseDistance = 0;

// The camera is held to 0.7 of the room's radius. A frame narrow for its
// model fits it from further out than that, and the first drag would pull
// the camera in and cut the model off: the room grows past the fit too.
const ROOM_ZOOM_REACH = 0.7;

const roomScale = computed(() =>
  Math.max(
    modelRoomScale.value,
    (fitDistance.value * 1.15) / (BACKDROP_RADIUS * ROOM_ZOOM_REACH),
  ),
);

watch(roomScale, (scale) => {
  backdrop.value?.scale.setScalar(scale);
  canvas.value?.context?.renderer?.invalidate();
});
const modelMaxDimension = ref(100);

// How far from the origin the furthest loaded model reaches: the models after
// the first are stacked above it.
const modelReach = ref(0);

const MIN_NEAR = 0.1;

// Depth precision falls with the square of the distance over the near plane,
// and a textured export's hull carries paint layers stacked a fraction of a
// millimetre apart: with the near plane fixed at 0.1 they fight at any
// distance that fits the ship. Half the gap to the models' bounding sphere
// keeps the near plane clear of them, while zoomed in it falls back to 0.1.
const nearPlaneFor = (cameraDistance: number) =>
  Math.max(MIN_NEAR, (cameraDistance - modelReach.value) / 2);

// Inside the room's walls: past them the room reads as a ball in the dark.
const maxZoomDistance = computed(() =>
  staged.value
    ? BACKDROP_RADIUS * roomScale.value * ROOM_ZOOM_REACH
    : Math.max(250, fitDistance.value * 3),
);

const starsVisible = computed(
  () =>
    offersBackgrounds.value && (background.value === "space" || !!skybox.value),
);

const STARS_RADIUS = 1.5;
const STARS_DEPTH = 1;

// The star shell's far side, seen from the camera zoomed all the way out: past
// the model's own far plane on anything larger than a fighter, which clipped
// every star.
const starsReach = computed(
  () => maxZoomDistance.value * (1 + STARS_RADIUS + STARS_DEPTH) * 1.05,
);

const CAMERA_FOV = 35;

// Room left around an uncontained model at its tightest fit.
const UNCONTAINED_MARGIN = 1.1;

// The canvas's, which Tres keeps the camera's own aspect in step with.
const cameraAspect = computed(() => innerWidth.value / innerHeight.value);

const cameraNear = computed(() => nearPlaneFor(fitDistance.value));

const cameraFar = computed(() =>
  Math.max(
    1000,
    fitDistance.value * 4 + modelMaxDimension.value,
    starsVisible.value ? starsReach.value : 0,
  ),
);

const cameraHeight = computed(() => (props.inline ? 15 : 30));

// The steepest the camera is allowed to look down, in degrees. The height
// above is in world units, which only reads as a shallow angle while every
// export is about the same size -- a normalised one is around 100 units
// across and fits at 145 away, so 30 above it is 12 degrees. An export
// uploaded untransformed, so its bounding box can be measured, is whatever
// size the game file is: the Cyclone is 5.7 units across and fits at 9 away,
// where the same 30 is 73 degrees, looking down on the roof.
//
// A cap rather than a fixed angle: anything already at or below it keeps the
// exact framing it has, which is every holo uploaded before the change.
const maxCameraElevation = computed(() => (props.inline ? 6 : 12));

const gridCellSize = computed(() =>
  Math.max(0.6, modelMaxDimension.value / 100),
);
const gridSectionSize = computed(() => gridCellSize.value * 4);
const gridPosition = computed<[number, number, number]>(() => [
  0,
  -modelMaxDimension.value * 0.55,
  0,
]);
const gridFadeDistance = computed(() =>
  Math.max(100, modelMaxDimension.value * 2),
);

// Measured once, a model keeps the scale of the box it loaded in: a modal still
// opening, a page still filling in around it, or a window resized since,
// leaves it too large or small.
const lastFrameSize = { width: 0, height: 0 };

// The model last framed, so it can be framed again when its box changes size.
const framed = shallowRef<{ size: Vector3; scene: Object3D }>();

const scaleLiveCamera = (ratio: number) => {
  if (!liveCamera) return;

  // About the orbit target: a view panned off the origin only moves closer.
  const target = liveControls?.target ?? new Vector3();
  liveCamera.position.sub(target).multiplyScalar(ratio).add(target);
  liveCamera.near = nearPlaneFor(liveCamera.position.length());
  liveCamera.updateProjectionMatrix();
  const { x, y, z } = liveCamera.position;
  lightPosition.value = [x, y, z];
  canvas.value?.context?.renderer?.invalidate();
};

const handleModelLoaded = (size: Vector3, scene: Object3D) => {
  // if (props.grid) {
  //   currentModel.value = scene;
  // }

  loading.value = false;
  emit("loaded");

  framed.value = { size, scene };
  lastFrameSize.width = holoViewer.value?.clientWidth ?? 0;
  lastFrameSize.height = holoViewer.value?.clientHeight ?? 0;
  frameSize.value = { ...lastFrameSize };
  // Framed first: the room is sized past the distance it settles on.
  frameModel(size, scene);
  placeBackdrop(size);
};

// `keepView` scales the camera's distance to the new fit along the way it
// faces now, rather than putting it back in the pose.
const frameModel = (size: Vector3, scene: Object3D, keepView = false) => {
  const bounds = new Box3()
    .setFromObject(scene)
    .getBoundingSphere(new Sphere());
  modelReach.value = Math.max(
    modelReach.value,
    bounds.center.length() + bounds.radius,
  );

  // Get canvas aspect ratio
  const aspect = cameraAspect.value; // width / height

  // Calculate which dimension dominates based on canvas aspect ratio
  // For wide screens (aspect > 1), horizontal dimension matters more
  // For tall screens (aspect < 1), vertical dimension matters more
  const horizontalSize = Math.max(size.x, size.z); // Model's horizontal extent
  const verticalSize = size.y; // Model's vertical extent

  // Adjust effective size based on aspect ratio
  // If canvas is wide, we can afford a wider model
  // If canvas is tall/square, vertical size becomes limiting factor
  const effectiveHorizontalSize = horizontalSize / Math.max(aspect, 1);
  const effectiveVerticalSize = verticalSize / Math.min(aspect, 1);

  // Use the larger of the two to ensure model fits
  const dominantSize = Math.max(effectiveHorizontalSize, effectiveVerticalSize);

  // Calculate distance using field of view
  const fovRadians = (CAMERA_FOV * Math.PI) / 180;

  const azimuth = (props.azimuth * Math.PI) / 180;

  if (props.contain) {
    // The frame as it is now: the cached aspect is the one it mounted with.
    const frame = holoViewer.value;
    const frameWidth = frame?.clientWidth ?? 0;
    const frameHeight = frame?.clientHeight ?? 0;
    const clear = frameHeight
      ? clearFrame(frameWidth, frameHeight, frameInsets.value)
      : undefined;
    const elevation = ((props.elevation ?? 0) * Math.PI) / 180;
    // The field of view the clear part of the frame spans.
    const tanVertical =
      Math.tan(fovRadians / 2) * (clear ? clear.height / frameHeight : 1);
    const tanHorizontal =
      Math.tan(fovRadians / 2) * (clear ? clear.width / frameHeight : 1);

    // The camera's axes, looking at the centred model from the pose. A
    // turntable is framed from every side it can be turned to: fitted from
    // its first angle alone, a ship turned side on runs out of the frame.
    const azimuths = props.turntable
      ? Array.from(
          { length: TURNTABLE_SIDES },
          (_, side) => azimuth + (side * 2 * Math.PI) / TURNTABLE_SIDES,
        )
      : [azimuth];
    const views = azimuths.map((angle) => {
      const toCamera = new Vector3(
        Math.sin(angle) * Math.cos(elevation),
        Math.sin(elevation),
        Math.cos(angle) * Math.cos(elevation),
      );
      const right = new Vector3(0, 1, 0).cross(toCamera).normalize();
      const up = toCamera.clone().cross(right);

      return { toCamera, right, up };
    });

    // The nearest distance at which every point of the model is still in
    // frame. Its box would do, but from an angle
    // the box's far corners stand well clear of the ship itself. A sample of
    // each mesh's points is enough to find the silhouette's edges.
    let reach = 0;
    let radius = 0;
    const point = new Vector3();
    scene.updateMatrixWorld(true);
    scene.traverse((node) => {
      const mesh = node as Mesh;
      const positions = mesh.isMesh
        ? mesh.geometry.getAttribute("position")
        : undefined;
      if (!positions) return;

      const step = Math.max(1, Math.floor(positions.count / 2000));
      for (let index = 0; index < positions.count; index += step) {
        // A skinned mesh's stored points are its bind pose; its bones say
        // where they are drawn.
        if ((mesh as SkinnedMesh).isSkinnedMesh) {
          (mesh as SkinnedMesh).getVertexPosition(index, point);
        } else {
          point.fromBufferAttribute(positions, index);
        }
        point.applyMatrix4(mesh.matrixWorld);
        radius = Math.max(radius, point.length());

        for (const { toCamera, right, up } of views) {
          const depth = point.dot(toCamera);
          reach = Math.max(
            reach,
            depth + Math.abs(point.dot(right)) / tanHorizontal,
            depth + Math.abs(point.dot(up)) / tanVertical,
          );
        }
      }
    });
    // The sphere it turns in, about the centre the camera orbits, fitted to
    // the narrower side of the frame.
    if (props.containAnyAngle) {
      const tanNarrow = Math.min(tanHorizontal, tanVertical);
      reach = Math.max(reach, radius / Math.sin(Math.atan(tanNarrow)));
    }

    // Room around it: a frame rarely shows its edges whole, the editor's fades
    // in from the left under the controls.
    reach *= props.containPadding;

    // Pushed to the right edge of the clear part when it is narrower there
    // than the room: the sphere it turns in, as wide as it is drawn.
    let offset = clear;
    if (clear && props.containAnyAngle && props.containAlign === "end") {
      const angle = Math.asin(Math.min(1, radius / reach));
      const halfWidth =
        (Math.tan(angle) / Math.tan(fovRadians / 2)) * (frameHeight / 2);
      const spare = clear.width / 2 - halfWidth - clear.width * END_MARGIN;

      if (spare > 0) offset = { ...clear, offsetX: clear.offsetX - spare };
    }
    applyViewOffset(frameWidth, frameHeight, offset);

    const previousReach = fitDistance.value;
    fitDistance.value = reach;
    modelMaxDimension.value = Math.max(size.x, size.y, size.z);

    if (keepView && liveCamera && previousReach > 0) {
      scaleLiveCamera(reach / previousReach);

      return;
    }

    const position: [number, number, number] = [
      Math.sin(azimuth) * Math.cos(elevation) * reach,
      Math.sin(elevation) * reach,
      Math.cos(azimuth) * Math.cos(elevation) * reach,
    ];

    cameraPosition.value = position;
    poseDistance = reach;
    lightPosition.value = position;

    return;
  }

  // The approximation above runs the model off the sides of a frame near
  // square, so it is held back to where the box, seen from the azimuth, fits
  // both fields of view.
  const tanVertical = Math.tan(fovRadians / 2);
  const framing = ((props.framingAzimuth ?? props.azimuth) * Math.PI) / 180;
  const across =
    Math.abs(Math.cos(framing)) * size.x + Math.abs(Math.sin(framing)) * size.z;
  const depth =
    Math.abs(Math.sin(framing)) * size.x + Math.abs(Math.cos(framing)) * size.z;
  const boxFit =
    (depth / 2 +
      Math.max(across / 2 / (tanVertical * aspect), size.y / 2 / tanVertical)) *
    UNCONTAINED_MARGIN;

  const distance = Math.max(
    boxFit,
    dominantSize / Math.tan(fovRadians / (aspect > 2 ? aspect * 0.75 : aspect)),
  );

  const previousDistance = fitDistance.value;
  fitDistance.value = distance;
  modelMaxDimension.value = Math.max(size.x, size.y, size.z);

  if (keepView && liveCamera && previousDistance > 0) {
    scaleLiveCamera(distance / previousDistance);

    return;
  }

  const height =
    props.elevation === undefined
      ? Math.min(
          cameraHeight.value,
          Math.tan((maxCameraElevation.value * Math.PI) / 180) * distance,
        )
      : Math.tan((props.elevation * Math.PI) / 180) * distance;

  const orbit =
    props.orbitElevation === undefined
      ? undefined
      : (props.orbitElevation * Math.PI) / 180;

  const position: [number, number, number] =
    orbit === undefined
      ? [Math.sin(azimuth) * distance, height, Math.cos(azimuth) * distance]
      : [
          Math.sin(azimuth) * Math.cos(orbit) * distance,
          Math.sin(orbit) * distance,
          Math.cos(azimuth) * Math.cos(orbit) * distance,
        ];

  cameraPosition.value = position;
  poseDistance = distance;
  lightPosition.value = position;
};

// A model against the right edge keeps this share of the clear width beside
// it.
const END_MARGIN = 0.08;

const frameInsets = computed(() =>
  internalFullscreen.value ? undefined : props.containInsets,
);

// The model's centre drawn at the clear part's centre rather than the frame's:
// the projection shifts, so orbiting and picking follow it.
const applyViewOffset = (
  width: number,
  height: number,
  clear?: ReturnType<typeof clearFrame>,
) => {
  const target = camera.value;
  if (!target) return;

  if (clear && (clear.offsetX || clear.offsetY)) {
    target.setViewOffset(
      width,
      height,
      clear.offsetX,
      clear.offsetY,
      width,
      height,
    );
  } else {
    target.clearViewOffset();
  }

  canvas.value?.context?.renderer?.invalidate();
};

watch(
  () => JSON.stringify(frameInsets.value ?? null),
  () => {
    if (!props.contain || !framed.value) return;

    frameModel(framed.value.size, framed.value.scene, true);
  },
);

const refitFrame = useDebounceFn(() => {
  const frame = holoViewer.value;
  if (!frame || !framed.value) return;

  const { clientWidth: width, clientHeight: height } = frame;
  // A hidden frame has nothing to fit to; it is fitted again once shown.
  if (!width || !height) return;
  if (width === lastFrameSize.width && height === lastFrameSize.height) return;

  lastFrameSize.width = width;
  lastFrameSize.height = height;
  frameModel(framed.value.size, framed.value.scene, true);
}, 150);

useResizeObserver(holoViewer, () => {
  const frame = holoViewer.value;
  if (frame) {
    frameSize.value = { width: frame.clientWidth, height: frame.clientHeight };
  }

  void refitFrame();
});

const handleRenderError = (error: Error) => {
  console.error("HoloViewer render error:", error);
  webglSupported.value = false;
};

// The holos that did not load, by path: those with a fallback are drawn by it.
const failedPaths = ref<string[]>([]);

// None while the phone is asked: the canvas contents render in a renderer of
// their own, which follows this list by itself and would start the download
// before the question takes the canvas away.
const shownModels = computed(() =>
  awaitingConfirmation.value
    ? []
    : props.models.map((model) =>
        model.fallback && failedPaths.value.includes(model.path)
          ? { ...model, ...model.fallback, fallback: undefined }
          : model,
      ),
);

// The failing files decode fine elsewhere, so an abort here is about the
// machine: how much memory it reports, and how many models this viewer holds.
// `deviceMemory` is Chromium-only and capped at 8.
const decodeContext = () => ({
  device_memory: String(
    (navigator as Navigator & { deviceMemory?: number }).deviceMemory ??
      "unknown",
  ),
  cores: String(navigator.hardwareConcurrency ?? "unknown"),
  models_in_viewer: String(props.models.length),
  low_power: String(isLowPowerDevice()),
});

// `model` as the caller gave it, so a failed fallback is reported by the path
// the caller knows; `shown` is the file that failed.
const handleModelError = (
  model: HoloModel,
  shown: HoloModel,
  error: unknown,
) => {
  // A decoder abort never reaches the error handler, and is the one failure
  // that says something about the export rather than the connection.
  const decoderError = dracoErrorMessage(error);
  if (decoderError) {
    reportError(
      new Error(`Holo could not be decoded: ${decoderError} (${shown.path})`),
      "HoloViewer#decode",
      decodeContext(),
    );
  }

  if (model.fallback && !failedPaths.value.includes(model.path)) {
    failedPaths.value = [...failedPaths.value, model.path];
    progress.value = 0;
    return;
  }

  loading.value = false;
  emit("unavailable", model.path);

  console.error(error);

  displayAlert({
    text: t("messages.holoViewer.modelLoader.failure"),
  });
};

const handleModelProgress = (loaded: number, total: number) => {
  progress.value = (loaded / total) * 100;
};

const currentModel = ref<Object3D>();

const _traverseEventObjects = (object: Mesh): Mesh => {
  if (object.parent && object.parent.type !== "Scene") {
    return _traverseEventObjects(object.parent as Mesh);
  }

  return object;
};

// const handleModelClick = (event: ModelClickEvent) => {
//   if (!event.object || !props.grid) {
//     return;
//   }

//   currentModel.value = traverseEventObjects(event.object);
// };

// Long enough for a piece's fade-in to finish once everything has landed.
const PORTRAIT_SETTLE_MS = 800;

const PORTRAIT_TIMEOUT_MS = 60_000;

// A head-and-shoulders picture of the figure once everything on it has
// loaded; nothing when it never does.
const capturePortrait = async (options: PortraitOptions = {}) => {
  try {
    await until(
      () =>
        !!framed.value &&
        !loading.value &&
        !busy.value &&
        !awaitingConfirmation.value,
    ).toBe(true, { timeout: PORTRAIT_TIMEOUT_MS, throwOnTimeout: true });
  } catch {
    return null;
  }

  await new Promise((resolve) => setTimeout(resolve, PORTRAIT_SETTLE_MS));

  const context = (
    canvas.value as {
      context?: {
        renderer?: { instance?: unknown };
        scene?: { value?: unknown };
      };
    }
  )?.context;
  const renderer = context?.renderer?.instance as WebGLRenderer | undefined;
  const scene = context?.scene?.value as Scene | undefined;
  if (!renderer?.domElement || !scene || !framed.value) return null;

  return renderPortrait(renderer, scene, framed.value.scene, {
    azimuth: props.azimuth,
    elevation: props.elevation,
    ...options,
  });
};

defineExpose({
  capturePortrait,
  fullscreen: internalFullscreen,
  enableFullscreen,
  disableFullscreen,
});
</script>

<template>
  <div
    class="holo-viewer"
    ref="holoViewer"
    :class="{
      'holo-viewer--inline': inline && !internalFullscreen,
      'holo-viewer--fullscreen': internalFullscreen,
      'holo-viewer--edge-to-edge': edgeToEdge && !internalFullscreen,
      'holo-viewer--framed': backdrop && !internalFullscreen,
      [`holo-viewer--${background}`]: offersBackgrounds,
    }"
  >
    <AppModalCloseBtn
      v-if="internalFullscreen"
      class="holo-viewer__close"
      data-test="holo-viewer-close"
      @click.prevent.stop="disableFullscreen"
    />
    <BtnGroup
      v-if="internalFullscreen || (controllable && !fullscreenActions)"
      class="holo-viewer__actions"
    >
      <Btn
        v-tooltip="autoRotateTooltip"
        :active="internalAutoRotate"
        data-test="holo-viewer-auto-rotate"
        @click="toggleAutoRotate"
      >
        <i class="fa-light fa-planet-ringed" />
      </Btn>
      <BtnDropdown
        v-if="actionsCollapsed"
        expand-top
        expand-left
        data-test="holo-viewer-menu"
      >
        <Btn
          v-if="!turntableLocked"
          :active="zoom"
          :aria-pressed="zoom"
          @click="toggleZoom"
        >
          <i class="fa-light fa-search-plus" />
          <span>{{ zoomTooltip }}</span>
        </Btn>
        <Btn
          v-if="colored"
          :active="color"
          :aria-pressed="color"
          @click="toggleColor"
        >
          <i class="fa-duotone fa-fill-drip" />
          <span>{{ colorTooltip }}</span>
        </Btn>
        <Btn
          v-if="grid"
          :active="gridVisible"
          :aria-pressed="gridVisible"
          data-test="holo-viewer-grid"
          @click="toggleGrid"
        >
          <i class="fa-light fa-grid" />
          <span>{{ gridTooltip }}</span>
        </Btn>
        <slot name="actions" :in-menu="true" />
      </BtnDropdown>
      <template v-else>
        <Btn
          v-if="!turntableLocked"
          v-tooltip="zoomTooltip"
          :active="zoom"
          @click="toggleZoom"
        >
          <i class="fa-light fa-search-plus" />
        </Btn>
        <Btn
          v-if="colored"
          v-tooltip="colorTooltip"
          :active="color"
          @click="toggleColor"
        >
          <i class="fa-duotone fa-fill-drip" />
        </Btn>
        <Btn
          v-if="grid"
          v-tooltip="gridTooltip"
          :active="gridVisible"
          data-test="holo-viewer-grid"
          @click="toggleGrid"
        >
          <i class="fa-light fa-grid" />
        </Btn>
        <slot name="actions" :in-menu="false" />
      </template>
      <BtnDropdown
        v-if="offersBackgrounds"
        expand-top
        expand-left
        data-test="holo-viewer-background"
      >
        <template #label>
          <i :class="BACKGROUND_ICONS[background]" />
          <span>{{ backgroundName(background) }}</span>
          <i class="fa-light fa-chevron-up" />
        </template>
        <Btn
          v-for="option in BACKGROUNDS"
          :key="option"
          :active="background === option"
          :data-test="`holo-viewer-background-${option}`"
          @click="background = option"
        >
          <i :class="BACKGROUND_ICONS[option]" />
          {{ backgroundName(option) }}
        </Btn>
      </BtnDropdown>
    </BtnGroup>

    <Loader
      v-if="loading && webglSupported && !awaitingConfirmation"
      :loading="loading"
      :progress="progress"
    />
    <Loader
      v-else-if="busy && webglSupported && !awaitingConfirmation"
      :loading="true"
      data-test="holo-viewer-busy"
    />
    <input v-if="debug" v-model="modelColor" type="color" />
    <WebglFallback v-if="!webglSupported" />
    <div
      v-else-if="awaitingConfirmation"
      class="holo-viewer__fallback"
      data-test="holo-viewer-too-large"
    >
      <i class="fa-light fa-cube" />
      <p>
        {{ t("messages.holoViewer.tooLarge", { size: totalSizeMb }) }}
      </p>
      <Btn
        data-test="holo-viewer-load-anyway"
        @click="confirmedSize = totalSize"
      >
        {{ t("actions.holoViewer.loadAnyway") }}
      </Btn>
    </div>
    <TresCanvas
      v-else
      class="holo-viewer__canvas"
      :clear-alpha="0"
      :shadows="!lowPower"
      :dpr="dpr"
      :power-preference="powerPreference"
      :antialias="!lowPower"
      ref="canvas"
      :render-mode="renderMode"
      :tone-mapping="textured ? NeutralToneMapping : ACESFilmicToneMapping"
      alpha
      :on-error="handleRenderError"
    >
      <!-- Set as properties, never as `args`: new args build a camera whose uuid
           is copied over, and the orbit controls, keyed by that uuid, come back
           without their change listener, so the light stops following. -->
      <TresPerspectiveCamera
        ref="camera"
        :position="cameraPosition"
        :fov="CAMERA_FOV"
        :near="cameraNear"
        :far="cameraFar"
      />
      <TresDirectionalLight
        v-if="!ownLighting"
        :position="lightPosition"
        :intensity="textured ? 1.5 : 2"
        :cast-shadow="!lowPower"
      />
      <RoomLighting v-if="textured" />
      <TresAmbientLight
        v-else
        :intensity="ownLighting ? 0.15 : lowPower ? 0.8 : 0.5"
      />
      <OrbitControls
        :auto-rotate="internalAutoRotate"
        :auto-rotate-speed="autoRotateSpeed"
        :enable-rotate="controllable || internalFullscreen"
        :enable-zoom="zoom && !turntableLocked"
        :min-polar-angle="turntableLocked ? turntablePolar : 0"
        :max-polar-angle="
          turntableLocked ? turntablePolar : staged ? FLOOR_POLAR : Math.PI
        "
        :zoom-speed="0.5"
        :min-distance="-50"
        :max-distance="maxZoomDistance"
        enable-damping
        :damping-factor="0.25"
        :enable-pan="panable || internalFullscreen"
        make-default
        @change="handleControlsChange"
      />
      <TransformControls v-if="currentModel" :object="currentModel" />
      <!-- Out past the camera's widest zoom, and sized with it, so a ship and a
           part sit in the same sky. -->
      <Stars
        v-if="starsVisible"
        :radius="maxZoomDistance * STARS_RADIUS"
        :depth="maxZoomDistance * STARS_DEPTH"
        :count="4000"
        :size="maxZoomDistance / 150"
      />
      <Skybox
        v-if="skybox"
        :key="skybox.src"
        :src="skybox.src"
        :opacity="skybox.opacity"
      />
      <primitive v-if="staged && backdrop" :object="backdrop" />
      <Grid
        v-if="grid && gridVisible"
        :args="[10, 10]"
        :position="gridPosition"
        cell-color="#82dbc5"
        :cell-size="gridCellSize"
        :cell-thickness="0.5"
        section-color="#fbb03b"
        :section-size="gridSectionSize"
        :section-thickness="1.3"
        :infinite-grid="true"
        :fade-from="0"
        :fade-distance="gridFadeDistance"
        :fade-strength="1"
      />
      <Suspense>
        <Model
          v-for="(model, index) in shownModels"
          :key="model.path"
          :model="model"
          :color="modelColor"
          :on-grid="grid"
          :mobile="lowPower"
          :hologram="hologram"
          :pickable="pickable"
          :fullscreen="internalFullscreen"
          :materialize="materialize"
          :offsetModel="shownModels[shownModels.indexOf(model) - 1]"
          @loaded="handleModelLoaded"
          @error="handleModelError(models[index], model, $event)"
          @progress="handleModelProgress"
          @mount-select="emit('mountSelect', $event)"
          @mount-point="emit('mountPoint', $event)"
          @box-point="emit('boxPoint', $event)"
          @built-in-point="emit('builtInPoint', $event)"
          @built-in-select="emit('builtInSelect', $event)"
          @door-point="emit('doorPoint', $event)"
          @door-select="emit('doorSelect', $event)"
          @cargo-point="emit('cargoPoint', $event)"
          @unplaced="emit('unplaced', $event)"
          @fell-back="emit('fellBack', $event)"
          @busy="busy = $event"
        />
        <template #fallback>
          <Loader :loading="true" :progress="progress" />
        </template>
      </Suspense>
    </TresCanvas>
    <!-- Laid over the canvas, and full screen with it. -->
    <slot />
  </div>
</template>

<style lang="scss" scoped>
@import "index";
</style>
