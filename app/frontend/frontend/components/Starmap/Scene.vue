<script lang="ts">
export default {
  name: "StarmapScene",
};
</script>

<script lang="ts" setup>
import {
  AdditiveBlending,
  AmbientLight,
  BufferGeometry,
  CanvasTexture,
  Float32BufferAttribute,
  Points,
  PointsMaterial,
  Color,
  Group,
  Mesh,
  MeshBasicMaterial,
  MeshLambertMaterial,
  PerspectiveCamera,
  PointLight,
  RepeatWrapping,
  SphereGeometry,
  Sprite,
  SpriteMaterial,
  SRGBColorSpace,
  TextureLoader,
  Vector2,
  Vector3,
  type Material,
  type Object3D,
  type Texture,
} from "three";
import { Line2 } from "three/examples/jsm/lines/Line2.js";
import { LineGeometry } from "three/examples/jsm/lines/LineGeometry.js";
import { LineMaterial } from "three/examples/jsm/lines/LineMaterial.js";
import { useLoop, useTres } from "@tresjs/core";
import { Html } from "@tresjs/cientos";
import StarmapLabel from "./Label.vue";
import StarmapGroupBadge from "./GroupBadge.vue";
import StarmapHangarBadge from "./HangarBadge.vue";
import StarmapMarkerPin from "./MarkerPin.vue";
// Imported rather than resolved: TresCanvas renders the scene with its own
// renderer, outside the app the directive is registered on.
import { vTooltip } from "@/shared/plugins/Tooltip";
import {
  markerTooltip,
  markTooltip,
  type StarmapMark,
  type StarmapMarker,
  type StarmapPeopleLabel,
} from "./hangar";
import { sun, surfaceTexture, type StarmapSun } from "./bodies";
import { useI18n } from "@/shared/composables/useI18n";
import {
  disposeMarkers,
  markerOf,
  markerTexture,
  MARKER_STATES,
  type MarkerState,
} from "./icons";
import { flightAt, pulseAt } from "./flight";
import { groupMarkers, silhouette, type ScreenMarker } from "./screen";
import type {
  StarmapHover,
  StarmapItem,
  StarmapRole,
  StarmapScene,
  StarmapVector,
} from "./layout";

type Props = {
  scene: StarmapScene;
  // What the camera is on: it orbits this and every flight ends at it.
  focusKey: string | null;
  // Whether places are named where there is room, and orbits drawn. What is
  // focused or under the pointer is named either way.
  showLabels?: boolean;
  showOrbits?: boolean;
  // The system the reader just stepped out of, which the systems view pulls
  // back from.
  cameFrom?: string | null;
  // The next system is loading: what is shown fades, so the old system's
  // bodies are not seen under the new system's name.
  waiting?: boolean;
  // The jumps of a planned route within this system, each from one point to
  // the next, in scene units.
  route?: [StarmapVector, StarmapVector][];
  // Something lies over the map: a route is not flown unasked behind it.
  covered?: boolean;
  // The reader's own ships and last flight, and the people they know, by the
  // item they are shown on.
  marks?: Map<string, StarmapMark>;
  // What was marked in open space, at its exact position.
  pins?: { marker: StarmapMarker; position: StarmapVector }[];
  // Whom the people in the marks are: the reader's friends and fleet mates,
  // or one fleet's members.
  peopleLabel?: StarmapPeopleLabel;
};

const props = withDefaults(defineProps<Props>(), {
  showLabels: true,
  showOrbits: true,
  cameFrom: null,
  waiting: false,
  route: () => [],
  covered: false,
  marks: () => new Map(),
  pins: () => [],
  peopleLabel: "people",
});

const emit = defineEmits<{
  // The reader picked something, or zoomed far enough out of what they were
  // on that the map stepped back out to what it belongs to.
  focus: [item: StarmapItem, zoomed?: boolean];
  // A system on the ring was opened.
  enter: [item: StarmapItem];
  // How much of the scene is shown while it fades between the systems and a
  // system, for what is drawn outside it: the system's sky.
  curtain: [shown: number];
  // A click on empty space let go of what was picked.
  release: [];
  // The reader wants to choose who sees a marker of theirs.
  share: [marker: StarmapMarker];
  // The jump of the route being flown, one past the last once all are, and
  // null while none is.
  flight: [leg: number | null];
  // What is under the pointer and where it is on the canvas, in CSS pixels,
  // for the tooltip over it; null once nothing is.
  hover: [hovered: StarmapHover | null];
}>();

const { camera, controls, renderer } = useTres();
const { t } = useI18n();
const { onBeforeRender } = useLoop();

// The smallest a thing is drawn, in pixels across: at true scale a planet seen
// from across its system is a fraction of a pixel.
const MIN_PIXELS: Record<StarmapRole, number> = {
  system: 34,
  // Above the largest planet's minimum: no gas giant is drawn past its sun.
  star: 72,
  planet: 24,
  moon: 15,
  place: 5,
};

// A planet or moon is drawn no smaller than its size on a compressed scale,
// so from afar Pyro V still reads as a giant and Euterpe as a speck: a
// radius of 1,000 km is 28 pixels across, and a gas giant's 48.
const BODY_PIXELS_AT_1000_KM = 28;
const BODY_PIXELS_CURVE = 0.35;
const BODY_PIXELS_RANGE = [14, 48] as const;

// The sizes above are for a desktop window. A phone fits the same system
// into a third of the width, so drawn at them the planets crowd onto their
// sun and each other; they shrink with the map's shorter side, down to this.
// A laptop's map, short as it is under the browser's bars, stays above it.
const SMALL_SCREEN_SIDE = 600;
const SMALL_SCREEN_SCALE = 0.6;
let pixelScale = 1;

const minPixelsOf = (entry: StarmapItem) => {
  if ((entry.role !== "planet" && entry.role !== "moon") || !entry.radius) {
    return MIN_PIXELS[entry.role] * pixelScale;
  }

  // Scene units are thousands of kilometres.
  const pixels = BODY_PIXELS_AT_1000_KM * entry.radius ** BODY_PIXELS_CURVE;
  return (
    Math.min(Math.max(pixels, BODY_PIXELS_RANGE[0]), BODY_PIXELS_RANGE[1]) *
    pixelScale
  );
};

// How near the pointer has to come to a thing to pick it, in pixels, and how
// close two have to be to count as one spot.
const PICK_PIXELS = 14;
const TIE_PIXELS = 3;

// An orbit narrower than this on screen, in pixels, is gone, and it takes
// this many more to fade fully in.
const ORBIT_GONE_PIXELS = 14;
const ORBIT_FADE_PIXELS = 20;

// How far each thing has grown towards its hovered size, and how quickly.
const lifts = new Map<string, number>();
const LIFT_EASE = 14;

// How much smaller a minor place's marker is than its kind's.
const MINOR_MARKER = 0.65;

const markerSizeOf = (entry: StarmapItem) =>
  markerOf(entry.kind).size * (entry.minor ? MINOR_MARKER : 1);

// How a place round the far side of its body is drawn: faint and small.
const FAR_SIDE_OPACITY = 0.3;
const FAR_SIDE_SCALE = 0.7;
// How far from its body's centre, in radii, the camera has to be for that.
const FAR_SIDE_FROM_RADII = 2.5;

// How close a group has to be zoomed for its places to stand apart, in
// pixels from their middle to the farthest of them.
const GROUP_SPREAD_PIXELS = 48;

// How long a flight takes, in seconds.
const FLIGHT_SECONDS = 1.8;

// One turn of a body's surface, as on the location pages.
const TURN_SECONDS = 90;

// Within this many of a body's radii the camera counts as close to it: a
// body it zooms toward becomes the focus, and a painted one stops turning.
const PLACES_NEAR = 14;

const items = computed(() => props.scene.items);
const byKey = computed(
  () => new Map(props.scene.items.map((entry) => [entry.key, entry])),
);

// --- The world ---
//
// Everything is drawn around a floating origin: the world group is moved so
// that the point the camera orbits sits at zero. Positions stay exact in
// JavaScript's doubles, and the GPU only ever sees what is near the camera,
// so an outpost a few hundred metres off a planet sixty gigametres from its
// star does not shake.

const world = new Group();
const bodies = new Group();
world.add(bodies);

// A ring in the app's accent around what is focused: the one place on the
// map where colour means "this one". A line two pixels wide whatever the
// zoom, turned to the camera each frame and kept just outside the edge the
// focused thing is drawn with.
const selectionMaterial = new LineMaterial({
  color: 0x428bca,
  linewidth: 2,
});
selectionMaterial.depthTest = false;
selectionMaterial.transparent = true;

const selection = (() => {
  const points: number[] = [];
  for (let step = 0; step <= 96; step += 1) {
    const angle = (step / 96) * Math.PI * 2;
    points.push(Math.cos(angle), Math.sin(angle), 0);
  }
  const geometry = new LineGeometry();
  geometry.setPositions(points);
  const ring = new Line2(geometry, selectionMaterial);
  ring.renderOrder = 3;
  ring.visible = false;
  return ring;
})();
world.add(selection);

// A planned route in the accent, like the selection ring: drawn over the
// bodies, since it runs around them and its ends sit on them.
const routeGroup = new Group();
routeGroup.renderOrder = 2;
world.add(routeGroup);
const routeMaterials: LineMaterial[] = [];

const ROUTE_COLOR = 0x428bca;
const FLOWN_COLOR = 0x5cb85c;

// What runs along the route: pulses in the direction of travel, and a marker
// that flies the jumps once, with a ring closing on it as its drive spools
// and a streak behind it as it jumps. Objects of their own, not points of one
// geometry, so their positions stay exact.
const PULSES_PER_LEG = 4;
const PULSE_PIXELS = 12;
// A jump shorter than this on screen, in pixels, is too short for pulses.
const PULSE_LEG_PIXELS = 60;
const MARKER_PIXELS = 34;
const SPOOL_PIXELS = [30, 12] as const;
// How much of a jump the streak covers at its longest.
const STREAK_SHARE = 0.4;
// How long a route is on screen before it is flown, in seconds.
const FLIGHT_DELAY = 0.8;

const glow = (color: number) => {
  const sprite = new Sprite(
    new SpriteMaterial({
      map: starDisc,
      color,
      transparent: true,
      depthTest: false,
      depthWrite: false,
      blending: AdditiveBlending,
    }),
  );
  sprite.renderOrder = 4;
  return sprite;
};

let routePulses: Sprite[][] = [];

const FORWARD = new Vector3(0, 0, 1);
const routeStart = new Vector3();
const routeEnd = new Vector3();
const routePoint = new Vector3();

// Seconds into the flight, counting up to zero while it waits to start.
let flightSeconds: number | null = null;
let flightLeg: number | null = null;
// Whether the reader asked for the flight, rather than it starting by itself.
let flightAsked = false;

const reportFlight = (leg: number | null) => {
  if (leg === flightLeg) return;
  flightLeg = leg;
  emit("flight", leg);
};

const flyRoute = () => {
  if (!props.route.length) return;

  flyTo(undefined);
  flightSeconds = -FLIGHT_DELAY;
  flightAsked = true;
};

const stopRoute = () => {
  flightSeconds = null;
  flightAsked = false;
  reportFlight(null);
};

const disposeRoute = () => {
  routeGroup.traverse((object) => {
    if (object instanceof Line2) object.geometry.dispose();
  });
  for (const material of routeMaterials) material.dispose();
  routeMaterials.length = 0;
  for (const pulse of routePulses.flat()) {
    pulse.material.dispose();
    pulse.removeFromParent();
  }
  routePulses = [];
  routeGroup.clear();
};

// The stars behind everything, carried with the camera so the sky never comes
// closer. Built the way a night sky looks: most stars at the edge of seeing,
// a few bright ones, in the colours of their temperatures, and a band of
// faint ones where the galaxy's disc runs across the sky. Seeded, so it is
// the same sky on every visit.
const STAR_COLORS: [number, number, number, number][] = [
  // r, g, b, how common
  [0.61, 0.69, 1.0, 0.1],
  [0.79, 0.84, 1.0, 0.2],
  [1.0, 1.0, 1.0, 0.25],
  [1.0, 0.96, 0.92, 0.2],
  [1.0, 0.86, 0.69, 0.15],
  [1.0, 0.76, 0.52, 0.1],
];

const starDisc = (() => {
  const canvas = document.createElement("canvas");
  canvas.width = 32;
  canvas.height = 32;
  const context = canvas.getContext("2d");
  if (context) {
    const gradient = context.createRadialGradient(16, 16, 0, 16, 16, 16);
    gradient.addColorStop(0, "rgba(255, 255, 255, 1)");
    gradient.addColorStop(0.35, "rgba(255, 255, 255, 0.8)");
    gradient.addColorStop(1, "rgba(255, 255, 255, 0)");
    context.fillStyle = gradient;
    context.fillRect(0, 0, 32, 32);
  }
  return new CanvasTexture(canvas);
})();

const marker = glow(0xffffff);
marker.visible = false;

const spoolRing = (() => {
  const points: number[] = [];
  for (let step = 0; step <= 64; step += 1) {
    const angle = (step / 64) * Math.PI * 2;
    points.push(Math.cos(angle), Math.sin(angle), 0);
  }
  const geometry = new LineGeometry();
  geometry.setPositions(points);
  return new Line2(
    geometry,
    new LineMaterial({ color: 0x92bce0, linewidth: 2, transparent: true }),
  );
})();

const streak = (() => {
  const geometry = new LineGeometry();
  geometry.setPositions([0, 0, 0, 0, 0, 1]);
  geometry.setColors([0, 0, 0, 0.75, 0.87, 0.96]);
  return new Line2(
    geometry,
    new LineMaterial({
      vertexColors: true,
      linewidth: 4,
      transparent: true,
      blending: AdditiveBlending,
    }),
  );
})();

for (const line of [spoolRing, streak]) {
  line.material.depthTest = false;
  line.material.depthWrite = false;
  line.renderOrder = 4;
  line.frustumCulled = false;
  line.visible = false;
}
// A group of its own, which is drawn after everything outside it: the sun is
// painted over the bodies and would cover a marker passing in front of it.
const flightGroup = new Group();
flightGroup.renderOrder = 3;
flightGroup.add(streak, spoolRing, marker);
world.add(flightGroup);

watch(
  () => props.route,
  (legs, drawn) => {
    // A refetch plans the same route again, which is not to be flown again.
    if (drawn && JSON.stringify(legs) === JSON.stringify(drawn)) return;

    disposeRoute();

    for (const [from, to] of legs) {
      const geometry = new LineGeometry();
      geometry.setPositions([...from, ...to]);

      const material = new LineMaterial({
        color: ROUTE_COLOR,
        linewidth: 2.5,
      });
      material.depthTest = false;
      material.depthWrite = false;
      routeMaterials.push(material);

      const object = new Line2(geometry, material);
      object.renderOrder = 2;
      routeGroup.add(object);

      const pulses = Array.from({ length: PULSES_PER_LEG }, () =>
        glow(0x92bce0),
      );
      routePulses.push(pulses);
      routeGroup.add(...pulses);
    }

    stopRoute();
    if (legs.length) flightSeconds = -FLIGHT_DELAY;
  },
  { immediate: true },
);

const PIXEL_RATIO =
  typeof window === "undefined" ? 1 : Math.min(window.devicePixelRatio || 1, 2);

const starField = (() => {
  let seed = 1337;
  const next = () => {
    seed = (seed * 16807) % 2147483647;
    return seed / 2147483647;
  };

  const tint = () => {
    let pick = next();
    for (const [r, g, b, share] of STAR_COLORS) {
      if (pick < share) return [r, g, b];
      pick -= share;
    }
    return [1, 1, 1];
  };

  // The galaxy's disc as a great circle tilted across the sky.
  const pole = new Vector3(0.35, 0.86, 0.37).normalize();
  const across = new Vector3(1, 0, 0).cross(pole).normalize();
  const along = new Vector3().crossVectors(pole, across);

  const direction = (band: boolean) => {
    if (!band) {
      const z = next() * 2 - 1;
      const angle = next() * Math.PI * 2;
      const ring = Math.sqrt(1 - z * z);
      return new Vector3(ring * Math.cos(angle), z, ring * Math.sin(angle));
    }

    // Close to the disc, thinning away from it.
    const angle = next() * Math.PI * 2;
    const height = (next() + next() + next() - 1.5) * 0.18;
    return across
      .clone()
      .multiplyScalar(Math.cos(angle))
      .addScaledVector(along, Math.sin(angle))
      .addScaledVector(pole, height)
      .normalize();
  };

  const layer = (
    count: number,
    size: number,
    brightness: [number, number],
    bandShare: number,
  ) => {
    const positions: number[] = [];
    const colors: number[] = [];

    for (let index = 0; index < count; index += 1) {
      positions.push(...direction(next() < bandShare).toArray());
      const light =
        brightness[0] + next() ** 2 * (brightness[1] - brightness[0]);
      const [r, g, b] = tint();
      colors.push(r * light, g * light, b * light);
    }

    const geometry = new BufferGeometry();
    geometry.setAttribute("position", new Float32BufferAttribute(positions, 3));
    geometry.setAttribute("color", new Float32BufferAttribute(colors, 3));

    const points = new Points(
      geometry,
      new PointsMaterial({
        // Device pixels: the same size on a dense screen as on any other.
        size: size * PIXEL_RATIO,
        map: starDisc,
        sizeAttenuation: false,
        vertexColors: true,
        transparent: true,
        depthTest: false,
        depthWrite: false,
        blending: AdditiveBlending,
      }),
    );
    // Behind the sky, which is drawn over the stars as the game draws it:
    // fully over Nyx's, at 0.6 over Pyro's gas.
    points.renderOrder = -1001;
    points.frustumCulled = false;
    return points;
  };

  const sky = new Group();
  sky.add(
    // The faint dust of the galaxy's band, then ordinary stars, then the few
    // bright ones.
    layer(12000, 1.8, [0.08, 0.32], 0.85),
    layer(3000, 2.4, [0.25, 0.75], 0.35),
    layer(260, 3.8, [0.75, 1], 0.2),
  );
  return sky;
})();

// How far outside the drawn edge the ring sits, in pixels.
const SELECTION_GAP_PIXELS = 5;
// How strongly the focused place, and its name, show through a body in front.
const BEHIND_OPACITY = 0.35;

const origin = new Vector3();

// A body is seen close up; a place is a dot a few pixels across and needs a
// fraction of the triangles, which a system of eight hundred of them adds up.
const sphere = new SphereGeometry(1, 64, 32);
const dot = new SphereGeometry(1, 12, 8);
const meshes = new Map<string, Object3D>();
const fades = new Map<string, number>();

// The places drawn as ghosts round the far side of their body this frame.
const farSide = new Set<string>();

// Markers that touch on screen, by the one drawn for them all: the places it
// stands for, which are not drawn.
let groups = new Map<string, string[]>();
// How many places each group's marker stands for, itself included, for the
// count on it. Only replaced when a count changes.
const groupCounts = shallowRef<Map<string, number>>(new Map());

const lineMaterials: LineMaterial[] = [];
const orbitLines: {
  body: string;
  center: Vector3;
  radius: number;
  line: Line2;
  material: LineMaterial;
  base: number;
}[] = [];
// How much of each moon's orbit can be seen, by the moon's key: the moon is
// shown with its orbit, and goes when the orbit shrinks to a few pixels.
const orbitFades = new Map<string, number>();
const textures: Texture[] = [];
const suns: StarmapSun[] = [];
const linkLines: { material: LineMaterial; base: number }[] = [];

// The labels' own elements, by key: their drop is set on them directly, since
// it changes on every frame of a zoom and Vue would redraw every label for it.
const labelElements = new Map<string, HTMLElement>();

// Orbits and tunnels in the app's neutral, as the connectors on the location
// pages: colour on the map is kept for what something is.
const LINE_COLOR = new Color(0xc8d0d8);
// The stage's backdrop, near enough: a line is mixed against it rather than
// blended, since a translucent line draws its joints twice and they show as
// a string of brighter dots.
const BACKDROP = new Color(0x0a1626);

const FOLLOWED_COLOR = new Color(0x428bca);

const lineColor = (amount: number, target = new Color(), tone = LINE_COLOR) =>
  target.lerpColors(BACKDROP, tone, amount);

// Lines a pixel and a half wide whatever the screen's pixel ratio: a plain
// three.js line is one device pixel, which a high-density screen all but
// loses.
const line = (
  points: number[],
  { amount, dashed = false }: { amount: number; dashed?: boolean },
) => {
  const geometry = new LineGeometry();
  geometry.setPositions(points);

  const material = new LineMaterial({
    color: lineColor(amount),
    linewidth: 1.5,
    dashed,
    dashScale: 1,
    dashSize: 0.8,
    gapSize: 0.6,
  });
  // A line on the map is a guide, not a body: it writes no depth, so a star
  // drawn after it covers it where the two meet.
  material.depthWrite = false;
  lineMaterials.push(material);

  const object = new Line2(geometry, material);
  object.computeLineDistances();
  return { object, material };
};

// Enough that the widest orbit on a wide screen still reads as a circle.
const ORBIT_STEPS = 512;

const circle = (radius: number) => {
  const points: number[] = [];
  for (let step = 0; step <= ORBIT_STEPS; step += 1) {
    const angle = (step / ORBIT_STEPS) * Math.PI * 2;
    points.push(Math.cos(angle) * radius, 0, Math.sin(angle) * radius);
  }
  return points;
};

const loader = new TextureLoader().setCrossOrigin("anonymous");
// Bumped on every rebuild, so a texture that arrives for a scene already torn
// down is thrown away rather than put on a disposed material.
let generation = 0;
// One load per surface: Pyro V and Ignis share theirs.
const gameSurfaces = new Map<string, Promise<Texture>>();

// The 5.0 surfaces have their clouds painted in, and some at a far lower
// resolution than the ground -- Bloom's show as blocks. Softened by a pixel as
// they load, the blocks read as cloud and the ground barely changes.
const SURFACE_SOFTEN_PIXELS = 1.2;

// A canvas blur reads past its edge as transparent, which fades the columns
// either side of the seam -- a dark meridian once the map wraps the sphere --
// and the polar rows. So the map is blurred inside a margin that carries on
// round the seam and repeats the rows at the poles.
const blurredMap = (
  image: CanvasImageSource,
  width: number,
  height: number,
  radius: number,
  settings?: CanvasRenderingContext2DSettings,
) => {
  const canvas = document.createElement("canvas");
  canvas.width = width;
  canvas.height = height;
  const context = canvas.getContext("2d", settings);

  const margin = Math.ceil(radius * 3);
  const padded = document.createElement("canvas");
  padded.width = width + 2 * margin;
  padded.height = height + 2 * margin;
  const pad = padded.getContext("2d");

  if (!context || !pad) return { canvas, context };

  for (const offset of [-width, 0, width]) {
    pad.drawImage(image, margin + offset, margin, width, height);
  }
  pad.drawImage(padded, 0, margin, padded.width, 1, 0, 0, padded.width, margin);
  pad.drawImage(
    padded,
    0,
    margin + height - 1,
    padded.width,
    1,
    0,
    margin + height,
    padded.width,
    margin,
  );

  context.filter = `blur(${radius}px)`;
  context.drawImage(padded, -margin, -margin);
  context.filter = "none";

  return { canvas, context };
};

const smoothed = (image: HTMLImageElement) =>
  new CanvasTexture(
    blurredMap(image, image.width, image.height, SURFACE_SOFTEN_PIXELS).canvas,
  );

const gameSurface = (url: string) => {
  let pending = gameSurfaces.get(url);

  if (!pending) {
    pending = loader.loadAsync(url).then((loaded) => {
      const texture = smoothed(loaded.image as HTMLImageElement);
      loaded.dispose();
      texture.colorSpace = SRGBColorSpace;
      texture.anisotropy = 4;
      return texture;
    });
    gameSurfaces.set(url, pending);
  }

  return pending;
};

// The game's own surface replaces the painted one once it has loaded; until
// then, or if it fails, the painted one stays. One that arrives after the
// scene it was for was torn down is thrown away.
const wrapInGameSurface = (
  material: MeshLambertMaterial,
  url: string,
  { terrain = false }: { terrain?: boolean } = {},
) => {
  const built = generation;

  gameSurface(url)
    .then((texture) => {
      if (built !== generation) {
        texture.dispose();
        return;
      }

      if (terrain) terrainMap(texture);

      if (!textures.includes(texture)) textures.push(texture);

      const painted = material.map;
      material.map = texture;
      material.needsUpdate = true;

      if (painted && painted !== texture) {
        painted.dispose();
        const index = textures.indexOf(painted);
        if (index !== -1) textures.splice(index, 1);
      }
    })
    .catch(() => undefined);
};

// The terrain maps are a quarter turn round from the game's surface: the
// surface at u matches them at u + 0.25.
const TERRAIN_U_OFFSET = 0.25;

const terrainMap = (texture: Texture) => {
  texture.wrapS = RepeatWrapping;
  texture.offset.x = TERRAIN_U_OFFSET;
  return texture;
};

// The elevation as relief under the light: the body's ranges and basins
// catch it where the surface alone is flat colour.
// The elevation is 16-bit, but a browser reads it at 8: smooth slopes come
// out as steps, and a bump map turns every step into a hard-edged patch. So
// it is softened once on load, and the relief kept gentle -- enough to catch
// the light on ranges and basins, not to draw the steps.
const RELIEF = 1.2;
const RELIEF_SOFTEN_PIXELS = 3;

const softened = (image: HTMLImageElement) => {
  const width = Math.min(image.width, 1024);

  return new CanvasTexture(
    blurredMap(image, width, width / 2, RELIEF_SOFTEN_PIXELS).canvas,
  );
};

const raiseRelief = (material: MeshLambertMaterial, url: string) => {
  const built = generation;
  const image = new Image();
  image.crossOrigin = "anonymous";

  image.onload = () => {
    if (built !== generation) return;

    const texture = terrainMap(softened(image));
    textures.push(texture);
    material.bumpMap = texture;
    material.bumpScale = RELIEF;
    material.needsUpdate = true;
  };
  image.src = url;
};

// How opaque the thickest cloud is: thin enough to see the ground through.
const CLOUD_COVER = 0.75;
const CLOUD_SOFTEN_PIXELS = 2;
// The share of a map read as its thickest cloud. The maps cover very
// different ranges -- Hurston's reaches 80%, Bloom's barely 35% -- so each is
// drawn against its own, and a thinly clouded body still shows its clouds.
const CLOUD_PEAK_SHARE = 0.01;

const peakOf = (data: Uint8ClampedArray) => {
  const counts = new Array<number>(256).fill(0);
  for (let index = 0; index < data.length; index += 4) counts[data[index]]++;

  let above = 0;
  const wanted = (data.length / 4) * CLOUD_PEAK_SHARE;
  for (let value = 255; value > 0; value--) {
    above += counts[value];
    if (above >= wanted) return value;
  }
  return 255;
};

// The cloud map is the cloud shader's data, its cover in the red channel;
// turned here into white cloud with that cover as its opacity.
const cloudsFrom = (image: HTMLImageElement) => {
  // Softened first, so cloud edges are soft rather than the map's texels.
  const { canvas, context } = blurredMap(
    image,
    1024,
    512,
    CLOUD_SOFTEN_PIXELS,
    { willReadFrequently: true },
  );

  if (context) {
    const pixels = context.getImageData(0, 0, canvas.width, canvas.height);
    const data = pixels.data;

    const peak = Math.max(peakOf(data), 1);

    for (let index = 0; index < data.length; index += 4) {
      const cover = Math.min(data[index] / peak, 1);
      data[index + 3] = cover ** 1.4 * 255 * CLOUD_COVER;
      data[index] = 255;
      data[index + 1] = 255;
      data[index + 2] = 255;
    }

    context.putImageData(pixels, 0, 0);
  }

  const texture = new CanvasTexture(canvas);
  texture.colorSpace = SRGBColorSpace;
  return terrainMap(texture);
};

const wrapInClouds = (material: MeshLambertMaterial, url: string) => {
  const built = generation;
  const image = new Image();
  image.crossOrigin = "anonymous";

  image.onload = () => {
    if (built !== generation) return;

    const texture = cloudsFrom(image);
    textures.push(texture);
    material.map = texture;
    material.needsUpdate = true;
  };
  image.src = url;
};

// The armistice zone around a place that is one as a whole, by the place's
// key: a faint shell at its true size, brighter towards its edge so the edge
// reads against the ground it stands in. It shows as its place does, and not
// from inside, where there is no edge to see.
const armisticeShells = new Map<string, Mesh>();
const ARMISTICE_COLOR = "#5cb85c";
const ARMISTICE_FILL = 0.14;
const ARMISTICE_RIM = 0.8;

const armisticeMaterial = () => {
  const material = new MeshBasicMaterial({
    color: new Color(ARMISTICE_COLOR),
    transparent: true,
    depthWrite: false,
  });

  material.onBeforeCompile = (shader) => {
    shader.uniforms.rim = { value: ARMISTICE_RIM };
    shader.uniforms.fill = { value: ARMISTICE_FILL };

    shader.vertexShader = shader.vertexShader
      .replace(
        "void main() {",
        "varying vec3 vRimNormal;\nvarying vec3 vRimView;\nvoid main() {",
      )
      .replace(
        "#include <project_vertex>",
        `#include <project_vertex>
        vRimNormal = normalize(normalMatrix * normal);
        vRimView = normalize(-mvPosition.xyz);`,
      );

    shader.fragmentShader = shader.fragmentShader
      .replace(
        "void main() {",
        "uniform float rim;\nuniform float fill;\nvarying vec3 vRimNormal;\nvarying vec3 vRimView;\nvoid main() {",
      )
      .replace(
        "#include <opaque_fragment>",
        `float edge = 1.0 - abs(dot(normalize(vRimNormal), normalize(vRimView)));
        diffuseColor.a *= fill + rim * pow(edge, 2.0);
        #include <opaque_fragment>`,
      );
  };

  return material;
};

// A body's cloud layer, by the body's key. The game's surfaces have their
// clouds painted in -- Bloom's in coarse blocks -- so the layer drifts to and
// fro over them rather than round the body, which would uncover them.
const cloudShells = new Map<string, Mesh>();
// How far above the ground the cloud is drawn.
const CLOUD_LIFT = 1.012;
const CLOUD_SWAY = 0.12;
const CLOUD_SWAY_SECONDS = 40;
let cloudTime = 0;

// The radius a body is drawn at, its cloud included.
const drawnRadius = (key: string, mesh: Object3D) =>
  mesh.scale.x * (cloudShells.has(key) ? CLOUD_LIFT : 1);

const disposeBodies = () => {
  generation += 1;
  cloudShells.clear();
  armisticeShells.clear();
  groups.clear();
  groupCounts.value = new Map();
  gameSurfaces.clear();
  bodies.traverse((object) => {
    // A marker's texture is shared across scenes; only its material is its own.
    if (object instanceof Sprite) object.material.dispose();
    if (object instanceof Mesh) {
      if (object.geometry !== sphere && object.geometry !== dot) {
        object.geometry.dispose();
      }
      (object.material as Material).dispose();
    }
  });
  for (const texture of textures) texture.dispose();
  for (const star of suns) star.dispose();
  bodies.clear();
  meshes.clear();
  fades.clear();
  lineMaterials.length = 0;
  orbitLines.length = 0;
  linkLines.length = 0;
  orbitFades.clear();
  textures.length = 0;
  suns.length = 0;
};

const build = (scene: StarmapScene) => {
  disposeBodies();

  for (const orbit of scene.orbits) {
    const center = byKey.value.get(orbit.center);
    if (!center) continue;

    const base = byKey.value.get(orbit.body)?.role === "moon" ? 0.2 : 0.26;
    const { object, material } = line(circle(orbit.radius), { amount: base });
    // Drawn around its centre, so a moon's orbit stays exact next to its
    // planet rather than inheriting the planet's distance from the star.
    object.position.set(...center.position);
    orbitLines.push({
      body: orbit.body,
      center: new Vector3(...center.position),
      radius: orbit.radius,
      line: object,
      material,
      base,
    });
    bodies.add(object);
  }

  for (const link of scene.links) {
    const base = link.temporary ? 0.24 : 0.32;
    const { object, material } = line([...link.from, ...link.to], {
      amount: base,
      dashed: link.temporary,
    });
    linkLines.push({ material, base });
    bodies.add(object);
  }

  if (scene.kind === "system") {
    bodies.add(new PointLight(0xffffff, 1.6, 0, 0));
  }
  // Enough that the night side still shows its surface: this is a map, and a
  // body half lost in the dark is half unreadable.
  bodies.add(new AmbientLight(0xffffff, 1.3));

  for (const entry of scene.items) {
    // A system on the ring is drawn as its star.
    if (entry.role === "star" || entry.role === "system") {
      const star = sun(entry.color, entry.unstable);
      star.object.position.set(...entry.position);
      suns.push(star);
      bodies.add(star.object);
      meshes.set(entry.key, star.object);
      continue;
    }

    let material: Material;

    if (entry.surface) {
      const map = surfaceTexture(entry.surface, entry.color, entry.slug);
      textures.push(map);
      const lambert = new MeshLambertMaterial({ map, transparent: true });
      material = lambert;
      // The surface the game's starmap wraps the body in. The 5.0 ground
      // colour is only the soil, without the rock and water it blends with,
      // and reads as a different planet; it is the texture until the map can
      // compose the ground the way the game does.
      if (entry.texture) {
        wrapInGameSurface(lambert, entry.texture);
      } else if (entry.ground) {
        wrapInGameSurface(lambert, entry.ground, { terrain: true });
      }
      if (entry.elevation) raiseRelief(lambert, entry.elevation);
    } else if (entry.role === "place") {
      // A place is its kind's glyph, the same size on screen at any distance.
      // Not depth tested: the body it stands on would cut it in half, so what
      // is behind a body is hidden by the occlusion test instead.
      // Every state is drawn up front: a texture is blank until its SVG has
      // loaded, and a marker would blink out on its first hover.
      for (const state of MARKER_STATES) markerTexture(entry.kind, state);
      const marker = new Sprite(
        new SpriteMaterial({
          map: markerTexture(entry.kind),
          transparent: true,
          depthTest: false,
          depthWrite: false,
        }),
      );
      marker.renderOrder = 2;
      marker.position.set(...entry.position);
      bodies.add(marker);
      meshes.set(entry.key, marker);

      if (entry.armistice) {
        const shell = new Mesh(sphere, armisticeMaterial());
        shell.position.set(...entry.armistice.position);
        shell.scale.setScalar(entry.armistice.radius);
        shell.renderOrder = 1;
        shell.visible = false;
        armisticeShells.set(entry.key, shell);
        bodies.add(shell);
      }
      continue;
    } else {
      material = new MeshBasicMaterial({
        color: new Color(entry.color),
        transparent: true,
        opacity: 0.9,
      });
    }

    const mesh = new Mesh(entry.surface ? sphere : dot, material);
    mesh.position.set(...entry.position);
    bodies.add(mesh);
    meshes.set(entry.key, mesh);

    if (entry.clouds) {
      const shell = new Mesh(
        sphere,
        new MeshLambertMaterial({
          transparent: true,
          opacity: 0,
          depthWrite: false,
        }),
      );
      shell.position.copy(mesh.position);
      shell.renderOrder = 1;
      cloudShells.set(entry.key, shell);
      bodies.add(shell);
      wrapInClouds(shell.material, entry.clouds);
    }
  }
};

// --- Flying ---

const UP = new Vector3(0, 1, 0);

const vector = (entry: StarmapItem) => new Vector3(...entry.position);

const anchorOf = (entry: StarmapItem) =>
  entry.anchor ? byKey.value.get(entry.anchor) : undefined;

// The body under a place, through the districts it is in; not the star.
const bodyFor = (entry: StarmapItem) => {
  let current = anchorOf(entry);
  while (current && !(current.radius && current.role !== "star")) {
    current = anchorOf(current);
  }
  return current;
};

// How many districts a place sits in: a sector's cluster is one deep.
const districtDepth = (entry: StarmapItem) => {
  let depth = 0;
  let current = anchorOf(entry);
  while (current?.kind === "district") {
    depth += 1;
    current = anchorOf(current);
  }
  return depth;
};

// How far above a place the camera sits, in its body's radii, by how many
// districts deep it is: a sector from high up, a cluster closer, a site in
// it closer still.
const PLACE_VIEWS = [0.5, 0.18, 0.06];

const OVERVIEW_DIRECTION = new Vector3(0, 0.55, 1).normalize();
// A portrait screen is fitted by its width, which leaves the low view of a
// landscape one a thin band across the middle with its bodies stacked on
// each other; from higher up the ring opens into the height there is.
const OVERVIEW_DIRECTION_PORTRAIT = new Vector3(0, 1.4, 1).normalize();

const overviewDirection = () => {
  const cam = camera.value;
  const portrait = cam instanceof PerspectiveCamera && cam.aspect < 1;
  return (portrait ? OVERVIEW_DIRECTION_PORTRAIT : OVERVIEW_DIRECTION).clone();
};
// The ring the overview fits: the outermost planet's orbit and a little more,
// for the stations and jump points out past it.
const OVERVIEW_REACH = 1.12;
// How much of the view, edge to centre, the ring may fill.
const OVERVIEW_FILL = 0.92;

// How far back the camera has to stand for a ring around the star to fit the
// view. Seen at an angle the near side of the ring is much closer than the
// star, so a fixed distance either crops it in a small window or leaves a
// large one empty; this tries distances until every point of it fits.
const fittingDistance = (radius: number) => {
  const cam = camera.value;
  if (!(cam instanceof PerspectiveCamera)) return radius * 1.35;

  const tanV = Math.tan((cam.fov * Math.PI) / 360);
  const tanH = tanV * cam.aspect;
  const direction = overviewDirection();
  const forward = direction.clone().negate();
  const right = new Vector3().crossVectors(forward, UP).normalize();
  const up = new Vector3().crossVectors(right, forward);
  const ring = new Vector3();
  const offset = new Vector3();

  const fits = (distance: number) => {
    const eye = direction.clone().multiplyScalar(distance);

    for (let step = 0; step < 48; step++) {
      const angle = (step / 48) * Math.PI * 2;
      ring.set(Math.cos(angle) * radius, 0, Math.sin(angle) * radius);
      offset.subVectors(ring, eye);
      const depth = offset.dot(forward);
      if (depth <= 0) return false;
      if (Math.abs(offset.dot(right)) / (depth * tanH) > OVERVIEW_FILL) {
        return false;
      }
      if (Math.abs(offset.dot(up)) / (depth * tanV) > OVERVIEW_FILL) {
        return false;
      }
    }
    return true;
  };

  let distance = radius;
  while (!fits(distance) && distance < radius * 20) distance *= 1.04;
  return distance;
};

// How much of the view, edge to centre along its narrower side, a focused
// body fills.
const BODY_FILL = 0.66;

const fillingDistance = (radius: number, tanHalf: number) =>
  radius / Math.sin(Math.atan(BODY_FILL * tanHalf));

// How far back the camera stands for a body to fill that much of the view.
// A portrait screen is narrower than it is tall, so a distance set for the
// height would leave the body overflowing either side.
const bodyDistance = (radius: number) => {
  const cam = camera.value;
  if (!(cam instanceof PerspectiveCamera)) return radius * 3.4;

  const tanV = Math.tan((cam.fov * Math.PI) / 360);
  return fillingDistance(radius, tanV * Math.min(cam.aspect, 1));
};

// How much farther back that puts the camera than a landscape view of the
// same body. What shows by the camera's distance is measured against it, or
// a portrait screen would stand too far off to see a body's places at all.
let viewStretch = 1;

const updateViewStretch = (cam: PerspectiveCamera) => {
  const tanV = Math.tan((cam.fov * Math.PI) / 360);
  viewStretch =
    fillingDistance(1, tanV * Math.min(cam.aspect, 1)) /
    fillingDistance(1, tanV);
};

// Whether the camera was last framed for a portrait screen: turning the
// device over frames the view again for the other.
let framedPortrait: boolean | null = null;

const overview = () => ({
  direction: overviewDirection(),
  distance: fittingDistance(props.scene.extent * OVERVIEW_REACH),
});

// Where the camera sits for an item, as a direction from it and a distance.
const viewOf = (entry: StarmapItem, current: Vector3) => {
  if (entry.role === "system") {
    return { direction: current.clone(), distance: 2.5 };
  }

  if (entry.role === "star") return overview();

  const position = vector(entry);

  // A body is seen from its star's side and a little off it, so it shows its
  // day side with the night drawing in at one edge.
  if (entry.radius) {
    const towardStar = position.clone().negate().setY(0).normalize();
    const aside = new Vector3().crossVectors(UP, towardStar);

    return {
      direction: towardStar
        .multiplyScalar(0.8)
        .addScaledVector(aside, 0.55)
        .addScaledVector(UP, 0.5)
        .normalize(),
      distance: bodyDistance(entry.radius),
    };
  }

  // A place on or over a body is seen from above it: a region from high
  // enough to take it in, a site in it from closer.
  const body = bodyFor(entry);

  if (body?.radius) {
    const outward = position.clone().sub(vector(body)).normalize();
    const depth = districtDepth(entry);

    return {
      direction: outward
        .multiplyScalar(0.8)
        .addScaledVector(current, 0.35)
        .normalize(),
      distance: body.radius * (PLACE_VIEWS[depth] ?? PLACE_VIEWS.at(-1)!),
    };
  }

  return { direction: current.clone(), distance: 4 };
};

const flight = {
  active: false,
  elapsed: 0,
  fromOrigin: new Vector3(),
  toOrigin: new Vector3(),
  fromDistance: 1,
  toDistance: 1,
  fromDirection: new Vector3(),
  toDirection: new Vector3(),
  // A flight hands the distance to the reader's zoom as soon as they scroll,
  // and the direction to them as soon as they drag; the origin it always
  // carries to the end.
  ownsDistance: true,
  ownsDirection: true,
};

// The key the camera last set out for, so a focus the scene asked for itself
// is not flown to a second time once it comes back as a prop.
let flownTo: string | null | undefined;

type Orbiting = {
  target?: Vector3;
  update?: () => void;
};

const orbiting = () => controls.value as Orbiting | null;

const flyTo = (entry: StarmapItem | undefined) => {
  const cam = camera.value;
  if (!cam) return;

  if (cam instanceof PerspectiveCamera) framedPortrait = cam.aspect < 1;

  const current = cam.position.clone().normalize();
  const view = entry ? viewOf(entry, current) : overview();

  flight.fromOrigin.copy(origin);
  flight.toOrigin.copy(entry ? vector(entry) : new Vector3());
  flight.fromDistance = Math.max(cam.position.length(), 1e-6);
  flight.toDistance = view.distance;
  flight.fromDirection.copy(current);
  flight.toDirection.copy(view.direction);
  flight.ownsDistance = true;
  flight.ownsDirection = true;
  flight.elapsed = 0;
  flight.active = true;

  flownTo = entry?.key ?? null;
};

const focused = computed(() =>
  props.focusKey ? byKey.value.get(props.focusKey) : undefined,
);

let dirty = true;

// --- Between the systems and a system ---
//
// The two are different scales, so the camera cannot fly from one into the
// other. Instead the star is kept and everything else fades: into a system,
// the camera dives at its star as the ring fades, and arrives far out over
// the system as it fades in; out of one, it climbs away from the star as the
// system fades, and the ring fades in as it pulls back from that system.

const CURTAIN_EASE = 6;
const curtain = { value: 1, goal: 1 };
let curtainReported = 1;
// What stays in view while the rest fades: the star the camera is on.
let curtainKeep: string | null = null;
// Between leaving one scene and arriving in the next, the focus the page
// reports is the old one's or none; the camera is not sent after it.
let crossing = false;
let leaving: (() => void) | null = null;

const shownOf = (entry: StarmapItem) =>
  entry.key === curtainKeep ? 1 : curtain.value;

const DIVE = 0.3;

// How close to its star, edge to edge on screen, a body or place is gone, and
// over how many pixels more it fades in: clear of the sun's glow.
const STAR_CLEAR_PIXELS = 4;
const STAR_CLEAR_FADE_PIXELS = 14;

const starItem = computed(() =>
  items.value.find((entry) => entry.role === "star"),
);
const PULL_BACK_FROM = 0.75;

const arrive = (scene: StarmapScene) => {
  crossing = false;
  entering = null;
  leaving?.();
  leaving = null;
  flight.active = false;
  curtain.value = 0;
  curtain.goal = 1;
  origin.set(0, 0, 0);
  originGoal.set(0, 0, 0);
  flownTo = undefined;

  if (scene.kind === "system") {
    curtainKeep =
      scene.items.find((entry) => entry.role === "star")?.key ?? null;
    // Far out over the system, with its star a point as it was at the end
    // of the dive, and zooming in from there. Set here rather than left to
    // the first frame: the new focus sends the camera off before that, and
    // it would start from the dive's distance, deep inside the system.
    zoom.distance = zoom.goal = scene.extent * ARRIVAL_DISTANCE;
    camera.value?.position.setLength(zoom.distance);
    return;
  }

  const left = scene.items.find((entry) => entry.slug === props.cameFrom);
  curtainKeep = left?.key ?? null;
  if (left) {
    origin.set(...left.position);
    originGoal.copy(origin);
    zoom.distance = zoom.goal = PULL_BACK_FROM;
    camera.value?.position.setLength(PULL_BACK_FROM);
  }
};

// Out of a system: climbs away from its star as the system fades, and
// resolves once only the star is left.
const leave = () =>
  new Promise<void>((resolve) => {
    const cam = camera.value;
    if (props.scene.kind !== "system" || !cam) {
      resolve();
      return;
    }

    crossing = true;
    entering = null;
    curtainKeep =
      props.scene.items.find((entry) => entry.role === "star")?.key ?? null;

    flight.fromOrigin.copy(origin);
    flight.toOrigin.set(0, 0, 0);
    flight.fromDistance = Math.max(cam.position.length(), 1e-6);
    flight.toDistance = props.scene.extent * ARRIVAL_DISTANCE;
    flight.fromDirection.copy(cam.position).normalize();
    flight.toDirection.copy(overview().direction);
    flight.ownsDistance = true;
    flight.ownsDirection = true;
    flight.elapsed = 0;
    flight.active = true;
    flownTo = null;

    leaving = resolve;
  });

const crossFrame = (delta: number) => {
  // The system fades once the climb is under way, not as it starts.
  if (leaving && flight.elapsed > FLIGHT_SECONDS * 0.3) curtain.goal = 0;

  curtain.value +=
    (curtain.goal - curtain.value) * Math.min(delta * CURTAIN_EASE, 1);
  if (Math.abs(curtain.goal - curtain.value) < 0.01) {
    curtain.value = curtain.goal;
  }
  if (curtain.value !== curtainReported) {
    curtainReported = curtain.value;
    emit("curtain", curtain.value);
  }

  if (curtain.value > 0.03) return;

  if (entering && !flight.active) {
    emit("enter", entering);
    entering = null;
  }

  if (leaving && !flight.active) {
    leaving();
    leaving = null;
  }
};

const starOf = (scene: StarmapScene) =>
  scene.items.find((entry) => entry.role === "star")?.key;

watch(
  () => props.scene,
  (scene, before) => {
    build(scene);
    dirty = true;
    // Another kind of scene, or another system: a refetch of the same one
    // is not an arrival.
    if (
      before &&
      (before.kind !== scene.kind || starOf(before) !== starOf(scene))
    ) {
      arrive(scene);
    }
  },
  { immediate: true },
);

watch(
  () => props.waiting,
  (waiting) => {
    if (!waiting) return;

    crossing = true;
    curtain.goal = 0;
    // From the systems view the star dived at stays; from another system
    // nothing of it does.
    if (props.scene.kind === "system") curtainKeep = null;
  },
);

watch(
  () => props.focusKey,
  (key) => {
    if (crossing) return;
    if (key !== flownTo) flyTo(focused.value);
  },
  { immediate: true },
);

const ease = (t: number) =>
  t < 0.5 ? 4 * t * t * t : 1 - (-2 * t + 2) ** 3 / 2;

const logLerp = (from: number, to: number, t: number) =>
  Math.exp(Math.log(from) * (1 - t) + Math.log(to) * t);

// From 0 before `from` to 1 after `to`, eased.
const phase = (t: number, from: number, to: number) =>
  ease(Math.min(Math.max((t - from) / (to - from), 0), 1));

// A flight rises until both ends are in view, crosses at that height, and
// comes down on the other side, the way a map flies between two places.
// Crossing and zooming at once would pass close over the empty space between
// them, which reads as heading somewhere else first.
const advance = (cam: PerspectiveCamera, delta: number) => {
  flight.elapsed += delta;
  const t = Math.min(flight.elapsed / FLIGHT_SECONDS, 1);
  const e = ease(t);

  origin.lerpVectors(flight.fromOrigin, flight.toOrigin, phase(t, 0.2, 0.8));
  originGoal.copy(origin);

  // Distance in log space: a flight from across a system to a planet's
  // surface spends its time evenly over every scale on the way.
  if (flight.ownsDistance) {
    const span = flight.fromOrigin.distanceTo(flight.toOrigin) * 1.1;
    const height = Math.max(flight.fromDistance, flight.toDistance, span);

    zoom.distance =
      t < 0.5
        ? logLerp(flight.fromDistance, height, phase(t, 0, 0.45))
        : logLerp(height, flight.toDistance, phase(t, 0.55, 1));
    zoom.goal = zoom.distance;
  }

  if (flight.ownsDirection) {
    const direction = flight.fromDirection
      .clone()
      .lerp(flight.toDirection, e)
      .normalize();
    cam.position.copy(direction);
  }

  if (t >= 1) {
    flight.active = false;

    // At the star, the camera keeps diving at it as the ring fades; the
    // system opens once only the star is left.
    if (entering) {
      crossing = true;
      curtainKeep = entering.key;
      curtain.goal = 0;
      zoom.goal = zoom.distance * DIVE;
    }
  }
};

// --- Zooming ---
//
// The map's own zoom rather than the orbit controls': smooth in log space so
// one gesture crosses scales evenly, toward what is under the pointer rather
// than always into the centre, and in step with flights instead of fighting
// them.

// How much one pixel of scroll zooms, and how quickly the view catches up.
const ZOOM_PER_PIXEL = 0.0017;
const ZOOM_EASE = 12;

const zoom = { distance: 0, goal: 0 };
// Where the origin is heading as the reader zooms toward something.
const originGoal = new Vector3();

// How close the camera may come to where it is centred: just outside the
// body it is centred on, or half a kilometre from anything else.
const nearest = () => {
  for (const entry of items.value) {
    if (!entry.radius) continue;
    const depth = originGoal.distanceTo(point.set(...entry.position));
    if (depth >= entry.radius) continue;

    // Measured from the surface, not the centre: a place on the ground,
    // a little under the radius or a little over it with the terrain, keeps
    // the camera just above the ground either way. Kept at a full radius
    // from the centre, places either side of the radius would flip the limit
    // between a thousand kilometres and half of one as a zoom passed them.
    return Math.max(entry.radius * 1.08 - depth, 0.0005);
  }
  return 0.0005;
};

// How close the camera has to come to something it is zooming toward before
// that becomes the focus: near enough that it fills a fair part of the view.
const reachOf = (entry: StarmapItem) => {
  if (entry.radius) return entry.radius * 25;

  const body = bodyFor(entry);
  return body?.radius ? body.radius * PLACES_NEAR * 1.2 : 30;
};

const clampGoal = () => {
  zoom.goal = Math.min(Math.max(zoom.goal, nearest()), props.scene.extent * 4);
};

const pointedAt = new Vector3();
const goalCamera = new Vector3();

const zoomBy = (factor: number, clientX: number, clientY: number) => {
  const cam = camera.value;
  if (!cam || zoom.distance === 0) return;

  if (flight.active && flight.ownsDistance) {
    flight.ownsDistance = false;
    zoom.goal = zoom.distance;
  }

  zoom.goal *= factor;
  clampGoal();

  if (props.scene.kind !== "system") return;

  // Out, the view stays centred where it is: zooming out is not going back.
  if (factor < 1) {
    // In: toward what is under the pointer, which becomes the focus once the
    // camera is close enough that zooming out again would not step back out.
    const entry = pick(clientX, clientY);
    if (!entry || entry.key === props.focusKey) return;

    pointedAt.set(...entry.position);
    if (!flight.active) originGoal.lerp(pointedAt, 1 - factor);

    goalCamera.copy(cam.position).setLength(zoom.goal).add(originGoal);

    // It becomes the focus without a flight: the view keeps easing toward
    // it as the zoom does. A flight sets off from a standstill, and zooming
    // through a body's places hands the focus on from one to the next, so the
    // view would stop and start at every one of them.
    if (goalCamera.distanceTo(pointedAt) < reachOf(entry) * 0.8) {
      flight.active = false;
      originGoal.copy(pointedAt);
      // Clamped against where the view now centres, or it would ease on
      // down inside the body it just reached.
      clampGoal();
      flownTo = entry.key;
      emit("focus", entry, true);
    }
  }
};

// The first flight waits for a camera: it is mounted beside the scene and can
// come after it. A system opens from far out, so arriving in one reads as
// the zoom into it that a click on the ring began.
const settle = (cam: PerspectiveCamera) => {
  if (zoom.distance === 0) {
    if (props.scene.kind === "system") {
      cam.position.setLength(props.scene.extent * ARRIVAL_DISTANCE);
    }
    zoom.distance = zoom.goal = cam.position.length() || 1;
  }
  if (flownTo === undefined && sized(cam)) flyTo(focused.value);
};

// The camera starts square and takes the canvas's shape a frame or two in;
// a view framed before then is framed for the wrong screen.
const sized = (cam: PerspectiveCamera) => {
  const element = canvas();
  if (!element?.clientHeight) return false;
  return (
    Math.abs(cam.aspect - element.clientWidth / element.clientHeight) < 0.01
  );
};

const ARRIVAL_DISTANCE = 30;

// A system on the ring the camera is flying into, opened when it arrives.
let entering: StarmapItem | null = null;

const move = (cam: PerspectiveCamera, delta: number) => {
  settle(cam);

  if (flight.active) advance(cam, delta);

  const k = 1 - Math.exp(-delta * ZOOM_EASE);

  if (!flight.active || !flight.ownsDistance) {
    zoom.distance = logLerp(zoom.distance, zoom.goal, k);
  }
  if (!flight.active) origin.lerp(originGoal, k);

  cam.position.setLength(zoom.distance);
  orbiting()?.target?.set(0, 0, 0);
};

// --- Near and far ---

const cameraWorld = new Vector3();
const scratch = new Vector3();

// From 1 within `near` down to 0 at twice it.
const nearness = (distance: number, near: number) =>
  Math.min(Math.max((near * 2 - distance) / near, 0), 1);

const chain = computed(() => {
  const keys = new Set<string>();
  let current = focused.value;
  while (current) {
    keys.add(current.key);
    current = anchorOf(current);
  }
  return keys;
});

// What is focused, and what it belongs to, always shows; the rest goes in
// the steps the layout gives each place as the camera moves away.
const fadeOf = (entry: StarmapItem) => {
  if (chain.value.has(entry.key)) return 1;

  // What is in a district only shows once the district is zoomed onto.
  const anchor = anchorOf(entry);
  if (anchor?.kind === "district" && !chain.value.has(anchor.key)) return 0;

  if (entry.role === "moon") return orbitFades.get(entry.key) ?? 1;
  if (entry.near === null) return 1;

  const from = entry.nearFrom === "anchor" ? (anchorOf(entry) ?? entry) : entry;
  const distance = cameraWorld.distanceTo(scratch.set(...from.position));

  return nearness(distance / viewStretch, entry.near);
};

// How far shown what stands on a body is.
const shownOn = (body: StarmapItem) => {
  if (!body.radius) return 0;
  const distance = cameraWorld.distanceTo(scratch.set(...body.position));
  return nearness(distance / viewStretch, body.radius * PLACES_NEAR);
};

// The body whose surface the camera is over: what is on its far side is
// neither labelled nor picked.
const occluder = computed(() => {
  const entry = focused.value;
  if (!entry) return undefined;
  if (entry.radius && entry.role !== "star") return entry;

  return bodyFor(entry);
});

// Every body that can stand between the camera and something else: a moon
// behind its planet, or a station on a moon's far side, is out of sight
// whichever of them is focused.
const solids = computed(() =>
  items.value.filter((entry) => entry.radius && entry.role !== "place"),
);

const toPoint = new Vector3();
const closest = new Vector3();
const fromCentre = new Vector3();

const behindBody = (point: Vector3, body: StarmapItem) => {
  if (!body.radius) return false;

  fromCentre.copy(cameraWorld).sub(scratchCentre.set(...body.position));
  toPoint.copy(point).sub(cameraWorld);
  const t = -fromCentre.dot(toPoint) / toPoint.lengthSq();
  if (t <= 0 || t >= 1) return false;

  closest.copy(fromCentre).addScaledVector(toPoint, t);
  return closest.length() < body.radius * 0.995;
};

// A body faded out of the view no longer hides what is behind it.
const occluded = (point: Vector3) =>
  solids.value.some(
    (body) => (fades.get(body.key) ?? 1) > 0.02 && behindBody(point, body),
  );

const scratchCentre = new Vector3();

// Hidden by the body it stands on, and by nothing else, while the body is
// seen whole. Down near the ground a ghost would sit on the ground in view
// and read as a place there.
const onFarSide = (entry: StarmapItem, at: Vector3) => {
  const body = bodyFor(entry);
  if (!body?.radius || (fades.get(body.key) ?? 1) <= 0.02) return false;
  const away = cameraWorld.distanceTo(scratchCentre.set(...body.position));
  if (away < body.radius * FAR_SIDE_FROM_RADII) return false;
  if (!behindBody(at, body)) return false;

  return !solids.value.some(
    (other) =>
      other.key !== body.key &&
      (fades.get(other.key) ?? 1) > 0.02 &&
      behindBody(at, other),
  );
};

// --- Per frame ---

const gatherGroups = (
  cam: PerspectiveCamera,
  width: number,
  height: number,
) => {
  const markers: (ScreenMarker & { entry: StarmapItem })[] = [];

  for (const entry of items.value) {
    if (entry.role !== "place" || farSide.has(entry.key)) continue;
    const mesh = meshes.get(entry.key);
    if (!(mesh instanceof Sprite) || !mesh.visible) continue;
    if ((fades.get(entry.key) ?? 1) < 0.5) continue;
    // What is kept in view behind a body is drawn faintly and stands alone.
    if (occluded(point.set(...entry.position))) continue;

    projected.copy(mesh.position).sub(origin).project(cam);
    if (projected.z > 1) continue;

    markers.push({
      key: entry.key,
      x: ((projected.x + 1) / 2) * width,
      y: ((1 - projected.y) / 2) * height,
      size: markerSizeOf(entry),
      entry,
    });
  }

  // What matters more stands for the rest. Grouped in the same order
  // whatever is hovered, so pointing at a group does not regroup it.
  markers.sort(
    (a, b) => a.entry.rank - b.entry.rank || a.key.localeCompare(b.key),
  );

  // What the reader is on is never folded into another: it stands for its
  // group instead.
  groups = new Map(
    [...groupMarkers(markers)].map(([head, members]) => {
      const focused = members.find((key) => key === props.focusKey);
      if (!focused) return [head, members];
      return [focused, [head, ...members.filter((key) => key !== focused)]];
    }),
  );

  for (const members of groups.values()) {
    for (const key of members) {
      const mesh = meshes.get(key);
      if (mesh) mesh.visible = false;
      fades.set(key, 0);
      const shell = armisticeShells.get(key);
      if (shell) shell.visible = false;
    }
  }

  const counts = groupCounts.value;
  const changed =
    counts.size !== groups.size ||
    [...groups].some(
      ([key, members]) => counts.get(key) !== members.length + 1,
    );
  if (changed) {
    groupCounts.value = new Map(
      [...groups].map(([key, members]) => [key, members.length + 1]),
    );
    // What was folded into a group loses its name, and what came out of one
    // may take its own.
    dirty = true;
  }
};

// Zooms in on a group until its places stand apart. False where the camera
// is already as close as it goes, and the group is picked as its marker.
const spreadGroup = (head: StarmapItem, members: string[]) => {
  const cam = camera.value;
  const element = canvas();
  if (!(cam instanceof PerspectiveCamera) || !element) return false;

  const places = [
    head,
    ...members.flatMap((key) => byKey.value.get(key) ?? []),
  ];
  const middle = new Vector3();
  for (const place of places) middle.add(point.set(...place.position));
  middle.divideScalar(places.length);

  // Measured on screen, not in space: places lined up along the view are
  // far apart in space and still on top of each other.
  const onScreen = (at: Vector3) => {
    projected.copy(at).sub(origin).project(cam);
    return new Vector2(
      ((projected.x + 1) / 2) * element.clientWidth,
      ((1 - projected.y) / 2) * element.clientHeight,
    );
  };
  const centre = onScreen(middle);
  const spread = Math.max(
    ...places.map((place) =>
      onScreen(point.set(...place.position)).distanceTo(centre),
    ),
    1,
  );

  const before = zoom.goal;
  const previousOrigin = originGoal.clone();

  originGoal.copy(middle);
  zoom.goal = zoom.distance * Math.min(0.5, spread / GROUP_SPREAD_PIXELS);
  clampGoal();

  if (zoom.goal < zoom.distance * 0.9) {
    flight.active = false;
    return true;
  }

  zoom.goal = before;
  originGoal.copy(previousOrigin);
  return false;
};

// The angle one pixel of the canvas covers, as of the last frame.
let framePerPixel = 1;

const discs: {
  key: string;
  x: number;
  y: number;
  across: number;
  away: number;
}[] = [];

const markerScreen = new Vector3();

const coveredByBody = (
  entry: StarmapItem,
  cam: PerspectiveCamera,
  away: number,
) => {
  if (entry.key === props.focusKey || entry.key === hoverKey.value) {
    return false;
  }

  markerScreen
    .set(...entry.position)
    .sub(origin)
    .project(cam);
  const element = canvas();
  const x = ((markerScreen.x + 1) / 2) * (element?.clientWidth ?? 1);
  const y = ((1 - markerScreen.y) / 2) * (element?.clientHeight ?? 1);

  return discs.some(
    (disc) =>
      disc.key !== entry.anchor &&
      disc.away < away * 1.5 &&
      Math.hypot(disc.x - x, disc.y - y) < disc.across + 6,
  );
};

const resolution = new Vector2();
const projected = new Vector3();
const point = new Vector3();

const motionQuery =
  typeof window !== "undefined"
    ? window.matchMedia?.("(prefers-reduced-motion: reduce)")
    : undefined;

const inView = (cam: PerspectiveCamera) =>
  props.route.every((leg) =>
    leg.every((end) => {
      projected
        .set(...end)
        .sub(origin)
        .project(cam);
      return (
        Math.abs(projected.x) <= 1 &&
        Math.abs(projected.y) <= 1 &&
        Math.abs(projected.z) <= 1
      );
    }),
  );

const animateRoute = (
  delta: number,
  elapsed: number,
  perPixel: number,
  motion: boolean,
  cam: PerspectiveCamera,
) => {
  const shown = routeGroup.visible && !crossing && !props.waiting;

  if (!motion) {
    flightSeconds = null;
    flightAsked = false;
  }

  if (flightSeconds !== null) {
    // A route is flown from its start once the camera is there to see it: on
    // the overview a reader who asked is taken to, or wherever they have all
    // of it in view.
    const ready =
      shown &&
      (flightSeconds >= 0 ||
        (!flight.active && (flightAsked || (!props.covered && inView(cam)))));

    flightSeconds = ready
      ? flightSeconds + Math.min(delta, 0.1)
      : -FLIGHT_DELAY;
  }

  const flying =
    flightSeconds !== null && flightSeconds >= 0
      ? flightAt(flightSeconds, props.route.length)
      : null;
  if (!flying && flightSeconds !== null && flightSeconds >= 0) {
    flightSeconds = null;
    flightAsked = false;
  }
  reportFlight(
    flying?.leg ?? (flightAsked && flightSeconds !== null ? 0 : null),
  );

  props.route.forEach(([from, to], leg) => {
    routeStart.set(...from);
    routeEnd.set(...to);

    const flown = !!flying && leg < flying.leg;
    routeMaterials[leg]?.color.setHex(flown ? FLOWN_COLOR : ROUTE_COLOR);

    const middle = routePoint.lerpVectors(routeStart, routeEnd, 0.5);
    const across =
      routeStart.distanceTo(routeEnd) /
      (perPixel * cameraWorld.distanceTo(middle));
    const pulsing = motion && !flown && across > PULSE_LEG_PIXELS;

    routePulses[leg]?.forEach((pulse, index) => {
      const along = pulseAt(elapsed, index, PULSES_PER_LEG);
      pulse.visible = pulsing && !(flying?.leg === leg && flying.along > along);
      if (!pulse.visible) return;

      pulse.position.lerpVectors(routeStart, routeEnd, along);
      pulse.scale.setScalar(
        PULSE_PIXELS * perPixel * cameraWorld.distanceTo(pulse.position),
      );
      pulse.material.opacity = Math.sin(along * Math.PI);
    });
  });

  const leg = flying
    ? props.route[Math.min(flying.leg, props.route.length - 1)]
    : undefined;
  marker.visible = shown && !!leg;
  spoolRing.visible = marker.visible && !!flying?.spool;
  streak.visible = marker.visible && (flying?.streak ?? 0) > 0.01;
  if (!flying || !leg) return;

  routeStart.set(...leg[0]);
  routeEnd.set(...leg[1]);
  const along = flying.leg >= props.route.length ? 1 : flying.along;
  marker.position.lerpVectors(routeStart, routeEnd, along);

  const pixel = perPixel * cameraWorld.distanceTo(marker.position);
  marker.scale.setScalar(MARKER_PIXELS * pixel);

  if (spoolRing.visible) {
    const [wide, tight] = SPOOL_PIXELS;
    spoolRing.position.copy(marker.position);
    spoolRing.quaternion.copy(cam.quaternion);
    spoolRing.scale.setScalar((wide + (tight - wide) * flying.spool) * pixel);
    spoolRing.material.opacity = flying.spool;
    spoolRing.material.resolution.copy(resolution);
  }

  if (streak.visible) {
    const tail = Math.max(0, along - STREAK_SHARE * flying.streak);
    streak.position.lerpVectors(routeStart, routeEnd, tail);
    const length = streak.position.distanceTo(marker.position);
    streak.visible = length > 0;
    streak.scale.set(1, 1, Math.max(length, 1e-9));
    routePoint.subVectors(routeEnd, routeStart).normalize();
    streak.quaternion.setFromUnitVectors(FORWARD, routePoint);
    streak.material.opacity = flying.streak;
    streak.material.resolution.copy(resolution);
  }
};

onBeforeRender(({ delta, elapsed }) => {
  const cam = camera.value;
  if (!(cam instanceof PerspectiveCamera)) return;

  updateViewStretch(cam);
  if (
    framedPortrait !== null &&
    framedPortrait !== cam.aspect < 1 &&
    sized(cam) &&
    !flight.active &&
    !leaving &&
    !entering
  ) {
    flyTo(focused.value);
  }

  move(cam, delta);
  crossFrame(delta);

  world.position.copy(origin).negate();
  starField.position.copy(cam.position);
  starField.scale.setScalar(Math.max(cam.position.length() * 4, 1));
  cameraWorld.copy(cam.position).add(origin);

  const distance = cam.position.length();
  cam.near = Math.max(distance * 1e-3, 1e-7);
  cam.far = 1e7;
  cam.updateProjectionMatrix();

  const element = canvas();
  const height = element?.clientHeight || 1;

  if (element) {
    resolution.set(element.clientWidth, element.clientHeight);
    for (const material of lineMaterials) material.resolution.copy(resolution);
    for (const material of routeMaterials) {
      material.resolution.copy(resolution);
    }
    pixelScale = Math.min(
      Math.max(
        Math.min(element.clientWidth, element.clientHeight) / SMALL_SCREEN_SIDE,
        SMALL_SCREEN_SCALE,
      ),
      1,
    );
  }

  const motion = !motionQuery?.matches;
  if (motion) {
    for (const star of suns) star.animate(elapsed);
    cloudTime += delta;
  }

  const perPixel = (2 * Math.tan((cam.fov * Math.PI) / 360)) / height;
  framePerPixel = perPixel;
  farSide.clear();

  // Where each body sits on screen and how wide it is drawn: a marker that
  // is not the body's own and lands on it gives way, so a planet is not
  // buried under the stations at its Lagrange points.
  discs.length = 0;
  for (const entry of items.value) {
    if (!entry.radius || entry.role === "place") continue;
    if (entry.role === "moon" && (orbitFades.get(entry.key) ?? 1) < 0.5) {
      continue;
    }

    point.set(...entry.position);
    const away = cameraWorld.distanceTo(point);
    projected.copy(point).sub(origin).project(cam);
    if (projected.z > 1) continue;

    discs.push({
      key: entry.key,
      x: ((projected.x + 1) / 2) * (element?.clientWidth ?? 1),
      y: ((1 - projected.y) / 2) * height,
      across: Math.max(
        silhouette(entry.radius, away) / perPixel,
        minPixelsOf(entry) / 2,
      ),
      away,
    });
  }

  // An orbit, and the moon on it, show while the orbit is wide enough on
  // screen to read: from a moon's planet they are all there, from across the
  // system they would be a knot of rings around a dot. One that is gone is
  // hidden rather than drawn in the backdrop's colour, which the stage's
  // gradient shows up as a dark ring.
  for (const orbit of orbitLines) {
    const across =
      orbit.radius / (perPixel * cameraWorld.distanceTo(orbit.center));
    const fade = Math.min(
      Math.max((across - ORBIT_GONE_PIXELS) / ORBIT_FADE_PIXELS, 0),
      1,
    );

    orbitFades.set(orbit.body, fade);
    orbit.line.visible = props.showOrbits && fade > 0.02;
    lineColor(orbit.base * fade * curtain.value, orbit.material.color);

    // The orbit of what is focused is drawn in the accent, a little wider:
    // the one ring the reader is following.
    const followed = orbit.body === props.focusKey;
    if (followed) {
      lineColor(
        fade * curtain.value * 0.75,
        orbit.material.color,
        FOLLOWED_COLOR,
      );
    }
    orbit.material.linewidth = followed ? 2 : 1.2;
  }

  // From far out a system is its star: what orbits it closes on it on
  // screen, and is let go before it is drawn over the sun.
  const star = props.scene.kind === "system" ? starItem.value : undefined;
  const starPixel = star
    ? perPixel * cameraWorld.distanceTo(scratch.set(...star.position))
    : 0;
  // The sun and what orbits it are drawn no smaller than a few pixels, so
  // they meet on screen long before their centres do: what counts is the gap
  // between the two as drawn.
  const starDrawn = star
    ? Math.max(
        (star.radius ?? 0) / starPixel,
        (MIN_PIXELS.star * pixelScale) / 2,
      )
    : 0;
  const clearOfStar = (entry: StarmapItem) => {
    if (!star || entry.key === star.key) return 1;
    const apart =
      point.set(...entry.position).distanceTo(scratch.set(...star.position)) /
      starPixel;
    const drawn =
      entry.role === "place"
        ? markerSizeOf(entry) / 2
        : Math.max((entry.radius ?? 0) / starPixel, minPixelsOf(entry) / 2) *
          (lifts.get(entry.key) ?? 1);
    const gap = apart - starDrawn - drawn;

    return Math.min(
      Math.max((gap - STAR_CLEAR_PIXELS) / STAR_CLEAR_FADE_PIXELS, 0),
      1,
    );
  };

  for (const entry of items.value) {
    const mesh = meshes.get(entry.key);
    if (!mesh) continue;

    const fade = fadeOf(entry) * shownOf(entry) * clearOfStar(entry);
    fades.set(entry.key, fade);
    point.set(...entry.position);

    // Grows under the pointer, over a moment rather than in one frame. Not
    // when focused: the ring marks that, and a zoom that hands the focus on
    // would shrink what it leaves.
    const lift = entry.key === hoverKey.value ? HOVER_LIFT : 1;
    const previous = lifts.get(entry.key) ?? 1;
    const lifted =
      previous + (lift - previous) * Math.min(delta * LIFT_EASE, 1);
    if (Math.abs(lifted - 1) < 0.001) lifts.delete(entry.key);
    else lifts.set(entry.key, lifted);
    const away = cameraWorld.distanceTo(point);

    if (mesh instanceof Sprite) {
      const shell = armisticeShells.get(entry.key);
      if (shell) shell.visible = false;

      if (fade > 0.02 && coveredByBody(entry, cam, away)) {
        fades.set(entry.key, 0);
        mesh.visible = false;
        continue;
      }

      // What the reader is on or pointing at stays drawn when a body turns
      // in front of it, faintly, so the eye keeps it while the camera comes
      // round. Its name is kept the same way.
      const hidden = occluded(point);
      const kept =
        hidden &&
        (entry.key === props.focusKey || entry.key === hoverKey.value);
      // What is round the far side of the body it stands on shows as a
      // faint, small ghost of itself: enough to tell there is more there,
      // never mistaken for what faces the reader. Behind another body it is
      // simply out of sight.
      const ghost = hidden && !kept && onFarSide(entry, point);
      mesh.visible = fade > 0.02 && (!hidden || kept || ghost);
      if (!mesh.visible) continue;

      if (shell && !hidden) {
        shell.visible =
          cameraWorld.distanceTo(shell.position) > shell.scale.x * 1.02;
        (shell.material as MeshBasicMaterial).opacity = fade;
      }

      if (ghost) {
        farSide.add(entry.key);
        fades.set(entry.key, 0);
      }

      const state: MarkerState = ghost
        ? "ghost"
        : entry.key === props.focusKey
          ? "selected"
          : entry.key === hoverKey.value
            ? "hover"
            : "rest";
      const map = markerTexture(entry.kind, state);
      if (mesh.material.map !== map) mesh.material.map = map;

      mesh.material.opacity =
        fade * (ghost ? FAR_SIDE_OPACITY : kept ? BEHIND_OPACITY : 1);
      mesh.scale.setScalar(
        markerSizeOf(entry) *
          (ghost ? FAR_SIDE_SCALE : 1) *
          perPixel *
          away *
          lifted,
      );
      continue;
    }

    mesh.visible = fade > 0.02;
    if (!mesh.visible) continue;

    if (mesh instanceof Mesh) {
      const material = mesh.material as MeshBasicMaterial;
      material.opacity = fade;
    }

    const minimum = (minPixelsOf(entry) / 2) * perPixel * away;

    // Only the size it is drawn at beyond its own grows: a body seen at its
    // true size keeps it, or its places would float off its ground.
    mesh.scale.setScalar(Math.max(entry.radius ?? 0, minimum * lifted));
    // A star has no opacity of its own to fade; it shrinks away instead.
    if (!(mesh instanceof Mesh)) mesh.scale.multiplyScalar(fade);

    const shell = cloudShells.get(entry.key);
    if (shell) {
      shell.scale.copy(mesh.scale).multiplyScalar(CLOUD_LIFT);
      // Thinner as the camera comes down to the surface, where the places
      // under the cloud are what the reader came for.
      (shell.material as MeshLambertMaterial).opacity =
        fade * (1 - 0.35 * shownOn(entry));
      shell.rotation.y =
        CLOUD_SWAY * Math.sin((cloudTime / CLOUD_SWAY_SECONDS) * Math.PI * 2);
    }

    // A painted body turns, from where it last stood, while nothing is shown
    // on it: its places stand on the ground, and the ground would carry them
    // off. The game's own surface never turns, so a place stays over the
    // ground the game puts it on.
    if (entry.surface && !entry.texture && motion && shownOn(entry) < 0.02) {
      mesh.rotation.y += (delta / TURN_SECONDS) * Math.PI * 2;
    }
  }

  if (element) gatherGroups(cam, element.clientWidth, height);
  placeMarks(perPixel);

  for (const link of linkLines) {
    lineColor(link.base * curtain.value, link.material.color);
  }

  routeGroup.visible = curtain.value > 0.5;
  animateRoute(delta, elapsed, perPixel, motion, cam);

  // The ring sits around the focused thing at the size it is drawn.
  const selected = props.focusKey ? meshes.get(props.focusKey) : undefined;
  const selectedItem = props.focusKey
    ? byKey.value.get(props.focusKey)
    : undefined;
  selection.visible =
    curtain.value > 0.5 &&
    !!selected?.visible &&
    !!selectedItem &&
    selectedItem.role !== "star" &&
    selectedItem.role !== "system" &&
    selectedItem.role !== "place";
  if (selection.visible && selected && selectedItem) {
    const away = cameraWorld.distanceTo(selected.position);
    const pixel = perPixel * away;
    // The ring lies flat through the body's centre, so it is sized to where
    // the body's edge is seen, past the cloud over it.
    const drawn =
      selected instanceof Sprite
        ? selected.scale.x / 2
        : silhouette(drawnRadius(selectedItem.key, selected), away) * away;

    selectionMaterial.opacity = occluded(point.set(...selectedItem.position))
      ? BEHIND_OPACITY
      : 1;
    selection.position.copy(selected.position);
    selection.quaternion.copy(cam.quaternion);
    selection.scale.setScalar(drawn + SELECTION_GAP_PIXELS * pixel);
    selectionMaterial.resolution.copy(resolution);
  }

  if (pointer.moved) {
    pointer.moved = false;
    const entry = pick(pointer.x, pointer.y);
    hoverKey.value = entry?.key ?? null;
    if (element) element.style.cursor = entry ? "pointer" : "";
    zoneKey = entry ? null : (pickZone(pointer.x, pointer.y)?.key ?? null);
  } else if (zoneKey) {
    // The view moves under a still pointer as it zooms or flies.
    zoneKey = pickZone(pointer.x, pointer.y)?.key ?? null;
  }

  // The camera has moved since the last render, and its matrices with it:
  // labels laid out against the old ones land somewhere else.
  cam.updateMatrixWorld();
  if (element) reportHover(cam, element);
  if (element) declutter(cam, element);
});

// --- Picking ---

const canvas = (): HTMLCanvasElement | null => {
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  const instance = renderer as any;
  return instance?.domElement ?? instance?.value?.domElement ?? null;
};

const hoverKey = shallowRef<string | null>(null);
// The place whose armistice zone is under the pointer, where no marker is.
// Kept apart from the hovered marker: the zone is not its place, which is
// not raised or named for it.
let zoneKey: string | null = null;

const pick = (clientX: number, clientY: number): StarmapItem | null => {
  const element = canvas();
  const cam = camera.value;
  if (!element || !cam) return null;

  const rect = element.getBoundingClientRect();
  let best: StarmapItem | null = null;
  let bestDistance = Infinity;
  let bestHidden = false;

  for (const entry of items.value) {
    const faded = (fades.get(entry.key) ?? 1) < 0.5;
    if (faded && entry.role !== "place") continue;

    point.set(...entry.position);
    const hidden = occluded(point);

    // A place is drawn faintly while a body stands in front of it, and what
    // is drawn answers the pointer. A ghost's fade is zeroed to keep its
    // name off, so its marker being shown is what counts for it.
    if (entry.role === "place" && hidden) {
      if (!meshes.get(entry.key)?.visible) continue;
    } else if (hidden || faded) {
      continue;
    }

    projected.copy(point).sub(origin).project(cam);
    if (projected.z > 1) continue;

    const x = ((projected.x + 1) / 2) * rect.width + rect.left;
    const y = ((1 - projected.y) / 2) * rect.height + rect.top;
    const distance = Math.hypot(x - clientX, y - clientY);

    const reach =
      entry.role === "place"
        ? Math.max(
            PICK_PIXELS,
            (markerSizeOf(entry) *
              (farSide.has(entry.key) ? FAR_SIDE_SCALE : 1)) /
              2,
          )
        : PICK_PIXELS;
    if (distance >= reach) continue;

    // What faces the reader wins over what is seen through a body.
    if (best && hidden !== bestHidden) {
      if (hidden) continue;
    } else if (best) {
      // Dots a few pixels apart are one spot to the pointer: the place that
      // matters more wins, as its label does.
      const closer = distance < bestDistance - TIE_PIXELS;
      const tied = Math.abs(distance - bestDistance) <= TIE_PIXELS;
      if (!closer && !(tied && entry.rank < best.rank)) continue;
    }

    best = entry;
    bestDistance = distance;
    bestHidden = hidden;
  }

  return best;
};

// The armistice zone under the pointer, as the place it is around: the
// smallest, where one lies inside another.
const pickZone = (clientX: number, clientY: number): StarmapItem | null => {
  const element = canvas();
  const cam = camera.value;
  if (!element || !cam) return null;

  const rect = element.getBoundingClientRect();
  let best: string | null = null;
  let bestRadius = Infinity;

  for (const [key, shell] of armisticeShells) {
    if (!shell.visible) continue;

    projected.copy(shell.position).sub(origin).project(cam);
    if (projected.z > 1) continue;

    const x = ((projected.x + 1) / 2) * rect.width + rect.left;
    const y = ((1 - projected.y) / 2) * rect.height + rect.top;
    const away = cameraWorld.distanceTo(shell.position);
    const radius = silhouette(shell.scale.x, away) / framePerPixel;
    if (Math.hypot(x - clientX, y - clientY) >= radius) continue;

    // A body in front of the zone hides it where the pointer is over it.
    const inFront = discs.some(
      (disc) =>
        disc.away < away &&
        Math.hypot(disc.x + rect.left - clientX, disc.y + rect.top - clientY) <
          disc.across,
    );

    if (!inFront && radius < bestRadius) {
      best = key;
      bestRadius = radius;
    }
  }

  return best ? (byKey.value.get(best) ?? null) : null;
};

const pointer = { x: 0, y: 0, moved: false, downX: 0, downY: 0 };

// Two fingers on a touch screen zoom as the wheel does, about their middle.
const touches = new Map<number, { x: number; y: number }>();
let pinch = 0;

const pinchSpan = () => {
  const [a, b] = [...touches.values()];
  return a && b ? Math.hypot(a.x - b.x, a.y - b.y) : 0;
};

const onPointerDown = (event: PointerEvent) => {
  pointer.downX = event.clientX;
  pointer.downY = event.clientY;
  // A drag turns the view from here on, whatever a flight was doing to it.
  flight.ownsDirection = false;

  if (event.pointerType === "touch") {
    touches.set(event.pointerId, { x: event.clientX, y: event.clientY });
    pinch = pinchSpan();
  }
};

const onPointerMove = (event: PointerEvent) => {
  pointer.x = event.clientX;
  pointer.y = event.clientY;
  pointer.moved = true;

  if (event.pointerType === "touch" && touches.has(event.pointerId)) {
    touches.set(event.pointerId, { x: event.clientX, y: event.clientY });
    const span = pinchSpan();

    if (pinch && span) {
      const [a, b] = [...touches.values()];
      zoomBy(pinch / span, (a.x + b.x) / 2, (a.y + b.y) / 2);
    }
    pinch = span;
  }
};

const onPointerEnd = (event: PointerEvent) => {
  touches.delete(event.pointerId);
  pinch = pinchSpan();
};

const onPointerLeave = () => {
  hoverKey.value = null;
  zoneKey = null;
};

// Where the hovered thing sits on screen, sent on whenever it moves by a
// pixel: the tooltip follows it as the camera turns.
let reported = "";
const hovered = new Vector3();

const reportHover = (cam: PerspectiveCamera, element: HTMLCanvasElement) => {
  const entry = hoverKey.value ? byKey.value.get(hoverKey.value) : undefined;
  const mesh = entry ? meshes.get(entry.key) : undefined;

  // Over the zone the tooltip follows the pointer: the zone has no one
  // point to sit over.
  const zoned = zoneKey ? byKey.value.get(zoneKey) : undefined;
  if (zoned) {
    const rect = element.getBoundingClientRect();
    const x = Math.round(pointer.x - rect.left);
    const y = Math.round(pointer.y - rect.top);
    const signature = `zone|${zoned.key}|${x}|${y}`;
    if (signature === reported) return;
    reported = signature;

    emit("hover", { item: zoned, x, y, group: [], zone: true });
    return;
  }

  if (!entry || !mesh?.visible) {
    if (reported) emit("hover", null);
    reported = "";
    return;
  }

  hovered.copy(mesh.position).sub(origin).project(cam);
  const x = Math.round(((hovered.x + 1) / 2) * element.clientWidth);
  const y = Math.round(((1 - hovered.y) / 2) * element.clientHeight);

  // Clear of the thing itself: above the edge it is drawn with.
  const height = element.clientHeight || 1;
  const perPixel = (2 * Math.tan((cam.fov * Math.PI) / 360)) / height;
  const away = cameraWorld.distanceTo(mesh.position);
  const lift = Math.round(
    mesh instanceof Sprite
      ? mesh.scale.x / 2 / (perPixel * away)
      : silhouette(drawnRadius(entry.key, mesh), away) / perPixel,
  );

  const group = (groups.get(entry.key) ?? []).flatMap(
    (key) => byKey.value.get(key) ?? [],
  );
  const signature = [
    entry.key,
    x,
    y - lift,
    ...group.map((place) => place.key),
  ].join("|");
  if (signature === reported) return;
  reported = signature;

  emit("hover", { item: entry, x, y: y - lift, group, zone: false });
};

// A drag turns the view; only a click picks.
const onPointerUp = (event: PointerEvent) => {
  const pinching = touches.size > 1;
  onPointerEnd(event);
  if (pinching) return;

  if (
    Math.hypot(event.clientX - pointer.downX, event.clientY - pointer.downY) > 4
  ) {
    return;
  }

  const entry = pick(event.clientX, event.clientY);

  // A click on empty space lets go of what was picked. The camera stays where
  // it is: the focus falls back to the star without a flight to it.
  if (!entry) {
    const centre = items.value.find(
      (item) => item.role === "star" || item.role === "system",
    );
    if (props.focusKey && props.focusKey !== centre?.key) {
      flownTo = props.scene.kind === "system" ? (centre?.key ?? null) : null;
      emit("release");
    }
    return;
  }

  // A system opens on a click: there is nothing on the ring to fly to.
  // A system is flown into: the camera closes on its star and the system
  // opens as it arrives.
  if (entry.role === "system") {
    flyTo(entry);
    entering = entry;
    return;
  }

  const members = groups.get(entry.key);
  if (members && spreadGroup(entry, members)) return;

  flyTo(entry);
  emit("focus", entry);
};

const onWheel = (event: WheelEvent) => {
  event.preventDefault();

  // Lines and pages, as some mice and settings report them, in pixels.
  const unit = event.deltaMode === 1 ? 16 : event.deltaMode === 2 ? 400 : 1;
  zoomBy(
    Math.exp(event.deltaY * unit * ZOOM_PER_PIXEL),
    event.clientX,
    event.clientY,
  );
};

let bound: HTMLCanvasElement | null = null;

const listeners = {
  pointerdown: onPointerDown,
  pointermove: onPointerMove,
  pointerleave: onPointerLeave,
  pointerup: onPointerUp,
  pointercancel: onPointerEnd,
  wheel: onWheel,
} as unknown as Record<string, EventListener>;

const bind = () => {
  const element = canvas();
  if (!element || element === bound) return;

  for (const [name, listener] of Object.entries(listeners)) {
    // The wheel is not passive: it zooms the map, not the page.
    element.addEventListener(name, listener, { passive: name !== "wheel" });
  }
  bound = element;
};

const unbind = () => {
  if (!bound) return;

  for (const [name, listener] of Object.entries(listeners)) {
    bound.removeEventListener(name, listener);
  }
  bound = null;
};

// The canvas is only there once the renderer is: bind on the first frame that
// has it, then stop looking.
onMounted(bind);
const { off: stopBinding } = onBeforeRender(() => {
  bind();
  if (bound) stopBinding();
});

onBeforeUnmount(() => {
  selection.geometry.dispose();
  selectionMaterial.dispose();
  disposeRoute();
  marker.material.dispose();
  for (const line of [spoolRing, streak]) {
    line.geometry.dispose();
    line.material.dispose();
  }
  starField.traverse((object) => {
    if (object instanceof Points) {
      object.geometry.dispose();
      (object.material as PointsMaterial).dispose();
    }
  });
  starDisc.dispose();
  unbind();
  disposeBodies();
  sphere.dispose();
  dot.dispose();
  disposeMarkers();
});

// --- Labels ---

const LABEL_HEIGHT = 14;
// A place's label is two lines: its kind over its name.
const PLACE_LABEL_HEIGHT = 26;
// From the marker's edge to the top of a place's label, as Label.vue sets
// it: room for the marker to grow under the pointer.
const PLACE_LABEL_GAP = 5;
const LABEL_CHAR_WIDTH = 6.5;

const shown = shallowRef<Set<string>>(new Set());
// The names shown although a body stands in front of what they name.
const behind = shallowRef<Set<string>>(new Set());
let lastSignature = "";

// How much a body under the pointer grows: enough to answer the
// pointer, not so much that it crowds what is around it.
const HOVER_LIFT = 1.15;

// How far under its point a name sits by default, as Label.vue draws it.
const LABEL_DROPS: Record<StarmapRole, number> = {
  system: 24,
  star: 24,
  planet: 15,
  moon: 15,
  place: 15,
};

// From a body's drawn edge to the middle of its name: half a line and a gap.
const LABEL_BELOW_PIXELS = 11;
// A label's element, found by its key and kept while it is in the page.
// Labels are drawn into the page outside this component's own tree, so a
// template ref never reaches them.
const labelElement = (key: string) => {
  const known = labelElements.get(key);
  if (known?.isConnected) return known;

  const found = document.querySelector<HTMLElement>(
    `[data-starmap-label="${CSS.escape(key)}"]`,
  );
  if (found) labelElements.set(key, found);
  else labelElements.delete(key);
  return found ?? undefined;
};

const declutter = (cam: PerspectiveCamera, element: HTMLCanvasElement) => {
  const width = element.clientWidth;
  const height = element.clientHeight;

  // Only laid out again when the view moved, the canvas was resized or what
  // is focused or hovered changed: not on every frame of an idle map.
  const signature = [
    ...cam.position.toArray().map((value) => value.toPrecision(6)),
    ...origin.toArray().map((value) => value.toPrecision(9)),
    width,
    height,
    props.focusKey,
    hoverKey.value,
    props.showLabels,
  ].join("|");
  if (!dirty && signature === lastSignature) return;
  lastSignature = signature;
  dirty = false;

  const important = (entry: StarmapItem) =>
    entry.key === props.focusKey || entry.key === hoverKey.value;

  // Down over a body's surface its own name would sit in the middle of the
  // view, on top of the place the reader flew to.
  const over = occluder.value;
  const underfoot =
    over?.radius && over.key !== props.focusKey
      ? cameraWorld.distanceTo(point.set(...over.position)) < over.radius * 3
      : false;

  const candidates = items.value
    .filter(
      (entry) =>
        ((props.showLabels && entry.labelled) || important(entry)) &&
        (fades.get(entry.key) ?? 1) >= 0.5 &&
        !(underfoot && entry.key === over?.key && !important(entry)),
    )
    .sort((a, b) => {
      if (important(a) !== important(b)) return important(a) ? -1 : 1;
      return a.rank - b.rank;
    });

  const placed: { x: number; y: number; half: number; height: number }[] = [];
  const next = new Set<string>();
  const nextBehind = new Set<string>();
  const perPixel = (2 * Math.tan((cam.fov * Math.PI) / 360)) / height;

  for (const entry of candidates) {
    point.set(...entry.position);
    const hidden = occluded(point);
    if (hidden && !important(entry)) continue;

    projected.copy(point).sub(origin).project(cam);
    if (projected.z > 1) continue;

    const x = ((projected.x + 1) / 2) * width;
    const y = ((1 - projected.y) / 2) * height;
    if (x < -50 || x > width + 50 || y < -20 || y > height + 20) continue;

    // A star's or a system's name is set in wide, spaced capitals.
    const wide = entry.role === "star" || entry.role === "system" ? 1.7 : 1;
    const half = (entry.name.length * LABEL_CHAR_WIDTH * wide) / 2;

    // A body's name goes under its disc as drawn, however large that is,
    // but not with the hover's growth: the name stays where it was. To a
    // tenth of a pixel: whole pixels step on every frame of a zoom while the
    // disc grows smoothly, and the name judders under it.
    const mesh = meshes.get(entry.key);
    const drop =
      mesh && !(mesh instanceof Sprite) && entry.role !== "system"
        ? Math.round(
            (silhouette(
              drawnRadius(entry.key, mesh) / (lifts.get(entry.key) ?? 1),
              cameraWorld.distanceTo(point),
            ) /
              perPixel +
              LABEL_BELOW_PIXELS) *
              10,
          ) / 10
        : undefined;
    const labelHeight =
      entry.role === "place" ? PLACE_LABEL_HEIGHT : LABEL_HEIGHT;
    const placeDrop =
      entry.role === "place"
        ? markerSizeOf(entry) / 2 + PLACE_LABEL_GAP + PLACE_LABEL_HEIGHT / 2
        : undefined;
    // Where the name is drawn, which is what has to stay clear of the rest.
    const labelY = y + (drop ?? placeDrop ?? LABEL_DROPS[entry.role]);

    // Clear of the other names, and of every disc but its own and, for a
    // place, the one it stands on: a name over the sun or over another body
    // reads as that one's, a moon's over its planet included.
    const ground = entry.role === "place" ? bodyFor(entry)?.key : undefined;
    const overlaps =
      placed.some(
        (other) =>
          Math.abs(other.x - x) < other.half + half &&
          Math.abs(other.y - labelY) < (other.height + labelHeight) / 2,
      ) ||
      discs.some((disc) => {
        if (disc.key === entry.key || disc.key === ground) return false;
        const nearestX = Math.min(Math.max(disc.x, x - half), x + half);
        const nearestY = Math.min(
          Math.max(disc.y, labelY - labelHeight / 2),
          labelY + labelHeight / 2,
        );
        return Math.hypot(disc.x - nearestX, disc.y - nearestY) < disc.across;
      });

    if (!overlaps || important(entry)) {
      placed.push({ x, y: labelY, half, height: labelHeight });
      next.add(entry.key);
      if (hidden) nextBehind.add(entry.key);

      // Set whenever it differs from what the element shows: a label drawn
      // anew starts at its role's default.
      const element = drop === undefined ? undefined : labelElement(entry.key);
      const transform = `translateY(${drop}px)`;
      if (element && element.style.transform !== transform) {
        element.style.transform = transform;
      }
    }
  }

  const sameSet = (a: Set<string>, b: Set<string>) =>
    a.size === b.size && [...a].every((key) => b.has(key));

  if (!sameSet(nextBehind, behind.value)) behind.value = nextBehind;

  const changed = !sameSet(next, shown.value);

  if (changed) {
    shown.value = next;
    // The labels that just appeared are drawn after this, and get their
    // place under their disc on the next pass.
    dirty = true;
  }
};

const groupBadges = computed(() =>
  [...groupCounts.value].flatMap(([key, count]) => {
    const item = byKey.value.get(key);
    return item ? [{ item, count }] : [];
  }),
);

// What of the reader's own is on a place that is not drawn right now -- in a
// group, or too small to show from this far -- goes on what is drawn for it:
// the group's marker, or the body it belongs to.
const holderOf = (key: string, heads: Map<string, string>) => {
  let entry = byKey.value.get(key);

  while (entry) {
    const head = heads.get(entry.key);
    if (head) return byKey.value.get(head);

    const mesh = meshes.get(entry.key);
    if (
      mesh?.visible &&
      !farSide.has(entry.key) &&
      (fades.get(entry.key) ?? 1) >= 0.5
    ) {
      return entry;
    }

    entry = entry.anchor ? byKey.value.get(entry.anchor) : undefined;
  }

  return undefined;
};

type HangarBadge = StarmapMark & { item: StarmapItem };

const hangarBadges = shallowRef<HangarBadge[]>([]);

const placeMarks = (perPixel: number) => {
  if (!props.marks.size) {
    if (hangarBadges.value.length) hangarBadges.value = [];
    return;
  }

  const heads = new Map<string, string>();
  for (const [head, members] of groups) {
    for (const key of members) heads.set(key, head);
  }

  const held = new Map<string, HangarBadge>();
  for (const [key, mark] of props.marks) {
    const item = holderOf(key, heads);
    if (!item) continue;

    const badge = held.get(item.key) ?? {
      item,
      ships: [],
      people: [],
      markers: [],
      lastSeen: false,
    };
    badge.ships = [...badge.ships, ...mark.ships];
    badge.people = [...badge.people, ...mark.people];
    badge.markers = [...badge.markers, ...mark.markers];
    badge.lastSeen ||= mark.lastSeen;
    held.set(item.key, badge);
  }

  const next = [...held.values()];
  const signature = (list: typeof next) =>
    list
      .map(
        (badge) =>
          `${badge.item.key}:${badge.ships.length}:${badge.people.length}:${badge.markers.map((marker) => `${marker.id}/${marker.name}`).join()}:${badge.lastSeen}`,
      )
      .join("|");
  if (signature(next) !== signature(hangarBadges.value)) {
    hangarBadges.value = next;
  }

  // Out from the marker's or the body's edge as drawn, which a zoom changes
  // on every frame: set on the element rather than through a re-render.
  for (const badge of next) {
    const mesh = meshes.get(badge.item.key);
    const element = hangarBadgeElement(badge.item.key);
    if (!mesh || !element) continue;

    const away = cameraWorld.distanceTo(mesh.position);
    const radius =
      mesh instanceof Sprite
        ? mesh.scale.x / 2 / (perPixel * away)
        : silhouette(drawnRadius(badge.item.key, mesh), away) / perPixel;
    const offset = `${Math.round(radius * Math.SQRT1_2)}px`;
    if (element.style.getPropertyValue("--starmap-hangar-offset") !== offset) {
      element.style.setProperty("--starmap-hangar-offset", offset);
    }
  }
};

const badgeTooltip = (badge: HangarBadge) =>
  markTooltip(badge, t, props.peopleLabel);

const hangarBadgeElements = new Map<string, HTMLElement>();

const hangarBadgeElement = (key: string) => {
  const known = hangarBadgeElements.get(key);
  if (known?.isConnected) return known;

  const found = document.querySelector<HTMLElement>(
    `[data-starmap-hangar="${CSS.escape(key)}"]`,
  );
  if (found) hangarBadgeElements.set(key, found);
  else hangarBadgeElements.delete(key);
  return found ?? undefined;
};

const labelled = computed(() =>
  items.value.filter((entry) => shown.value.has(entry.key)),
);

// A step of the zoom buttons, around wherever the view is centred.
const zoomStep = (factor: number) => {
  if (zoom.distance === 0) return;

  if (flight.active && flight.ownsDistance) {
    flight.ownsDistance = false;
    zoom.goal = zoom.distance;
  }

  zoom.goal *= factor;
  clampGoal();
};

defineExpose({
  reframe: () => flyTo(focused.value),
  zoomStep,
  leave,
  flyRoute,
  stopRoute,
});
</script>

<template>
  <primitive :object="starField" />
  <primitive :object="world">
    <Html
      v-for="entry in labelled"
      :key="entry.key"
      :position="entry.position"
      center
      pointer-events="none"
      :z-index-range="[1, 10]"
    >
      <StarmapLabel
        :name="entry.name"
        :role="entry.role"
        :kind="
          entry.role === 'place'
            ? t(`labels.location.kinds.${entry.kind}`)
            : undefined
        "
        :gap="entry.role === 'place' ? markerSizeOf(entry) / 2 : undefined"
        :data-starmap-label="entry.key"
        :selected="entry.key === focusKey || entry.key === hoverKey"
        :behind="behind.has(entry.key)"
      />
    </Html>
    <Html
      v-for="badge in groupBadges"
      :key="`group-${badge.item.key}`"
      :position="badge.item.position"
      center
      pointer-events="none"
      :z-index-range="[1, 10]"
    >
      <StarmapGroupBadge
        :count="badge.count"
        :size="markerSizeOf(badge.item)"
      />
    </Html>
    <Html
      v-for="badge in hangarBadges"
      :key="`hangar-${badge.item.key}`"
      :position="badge.item.position"
      center
      pointer-events="none"
      :z-index-range="[1, 10]"
    >
      <StarmapHangarBadge
        v-tooltip="{
          content: badgeTooltip(badge),
          preserveLineBreaks: true,
          multiline: true,
        }"
        :ships="badge.ships.length"
        :people="badge.people.length"
        :markers="badge.markers.length"
        :last-seen="badge.lastSeen"
        :people-label="peopleLabel"
        :data-starmap-hangar="badge.item.key"
      />
    </Html>
    <Html
      v-for="pin in pins"
      :key="`marker-${pin.marker.id}`"
      :position="pin.position"
      center
      pointer-events="none"
      :z-index-range="[1, 10]"
    >
      <StarmapMarkerPin
        v-tooltip="{
          content: markerTooltip(pin.marker, t),
          preserveLineBreaks: true,
          multiline: true,
        }"
        :marker="pin.marker"
        @share="emit('share', pin.marker)"
      />
    </Html>
  </primitive>
</template>
