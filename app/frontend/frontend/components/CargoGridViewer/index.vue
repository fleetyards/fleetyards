<script lang="ts">
export default {
  name: "CargoGridViewer",
};
</script>

<script lang="ts" setup>
import WebglFallback from "@/shared/components/WebglFallback/index.vue";
import { useWebglSupport } from "@/shared/composables/useWebglSupport";
import { TresCanvas, useLoop, useTres } from "@tresjs/core";
import { OrbitControls, Grid, Html } from "@tresjs/cientos";
import type { Group } from "three";
import CargoGridDragHandler from "./CargoGridDragHandler.vue";
import CargoGridArrangeHandler, {
  type ArrangeHold,
} from "./CargoGridArrangeHandler.vue";
import type { CargoHold } from "@/services/fyApi";
import {
  type ContainerRequest,
  type GridItem,
  type ShipEntry,
  SCU_UNIT,
  CONTAINER_DEFS,
  containerDef,
  containerColor,
  SHIP_COLORS,
} from "./constants";
import {
  occupy,
  placeInGrid,
  type ContainerPlacement,
} from "@/shared/utils/CargoContainers";
import {
  BoxGeometry,
  EdgesGeometry,
  MeshBasicMaterial,
  LineBasicMaterial,
  Color,
  Vector2,
} from "three";
import { LineMaterial } from "three/examples/jsm/lines/LineMaterial.js";
import Btn from "@/shared/components/base/Btn/index.vue";
import Popover from "@/shared/components/Popover/index.vue";
import { createReusableTemplate, useElementSize } from "@vueuse/core";
import {
  BtnSizesEnum,
  BtnVariantsEnum,
} from "@/shared/components/base/Btn/types";

import { useI18n } from "@/shared/composables/useI18n";
import { useMobile } from "@/shared/composables/useMobile";
import { type CargoHoldGroup, groupCargoHolds } from "./grouping";
import { holdPlacement } from "./placement";
import { stackContainers } from "./stacking";
import {
  holdKeys,
  isRotated,
  landingSpot,
  liftable,
  orientation,
  pinPlacements,
  restsOnPinned,
  sameSpot,
  type HoldGridState,
  type PinnedPlacement,
  type Spot,
} from "./arrangement";
import { useLowPowerDevice } from "@/shared/composables/useLowPowerDevice";
import { buildHoldMarking, type HoldMarking } from "./holdMarking";
import ModelLighting from "./ModelLighting/index.vue";
import CargoGridViewerContainer from "./Container/index.vue";
import { type ContainerLook } from "./containerLooks";
import {
  containerInstancesKey,
  createContainerInstances,
} from "./containerInstances";
import { drawnAsModels, useContainerModels } from "./containerModels";
import { useCargoContainers } from "@/frontend/composables/useCargoContainers";
import {
  type LoadedContainer,
  useContainerLoading,
} from "./useContainerLoading";

const { t } = useI18n();

const mobile = useMobile();

const lowPower = useLowPowerDevice();

const dpr = computed(() =>
  mobile.value
    ? Math.min(window.devicePixelRatio, 1.5)
    : window.devicePixelRatio,
);

const powerPreference = computed<WebGLPowerPreference>(() =>
  mobile.value ? "low-power" : "default",
);

const { webglSupported } = useWebglSupport();

type Props = {
  cargoHolds: CargoHold[];
  ships?: ShipEntry[];
  containerRequests?: ContainerRequest[];
  compact?: boolean;
  // Crates a player stood by hand, and whether they may move them.
  placements?: PinnedPlacement[];
  arrangeable?: boolean;
};

const props = withDefaults(defineProps<Props>(), {
  ships: () => [],
  containerRequests: () => [],
  compact: false,
  placements: () => [],
  arrangeable: false,
});

const emit = defineEmits<{
  fillHold: [shipIndex: number];
  arrange: [placements: PinnedPlacement[]];
}>();

const isMultiShipMode = computed(() => props.ships.length > 1);

type PlacedContainer = {
  // Which of its ship's containers of that size it is.
  nth?: number;
  // The slug of what is in it, where it is known.
  commodity?: string;
  // What stands there instead of a container.
  item?: GridItem;
  // The stock position it holds, and its cells in its hold.
  positionId?: string;
  spot?: Spot;
  size: number;
  position: [number, number, number];
  dimensions: [number, number, number];
  color: string;
};

type HoldLayout = {
  holdIndex: number;
  dimensions: [number, number, number];
  position: [number, number, number];
  rotation: [number, number, number, number];
  containers: PlacedContainer[];
};

type HoldGroupLayout = {
  key: string;
  label: string;
  position: [number, number, number];
  holds: HoldLayout[];
};

type PackResult = {
  groups: HoldGroupLayout[];
  grids: (HoldGrid | null)[];
  placed: Record<number, number>;
  notPlaced: Record<number, number>;
};

// 2D hold arrangement: find layout with minimum bounding volume
type Placement = {
  hi: number;
  // The corner and the reach of the hold's box along the floor (x, y) and up
  // (z), in SCU.
  ox: number;
  oy: number;
  oz: number;
  gx: number;
  gy: number;
  gz: number;
  // The cells along the hold's own length, width and height.
  cells: { x: number; y: number; z: number };
  rotation: [number, number, number, number];
};
type ArrangeResult = {
  boundingVolume: number;
  groupWidthSCU: number;
  groupDepthSCU: number;
  groupHeightSCU: number;
  positions: {
    hi: number;
    pos: [number, number, number];
    dims: [number, number, number];
    rotation: [number, number, number, number];
    gridX: number;
    gridY: number;
    gridZ: number;
  }[];
};

function placementsToResult(placements: Placement[]): ArrangeResult {
  let minX = Infinity,
    maxX = -Infinity,
    minY = Infinity,
    maxY = -Infinity,
    minZ = Infinity,
    maxZ = -Infinity;
  for (const p of placements) {
    minX = Math.min(minX, p.ox);
    maxX = Math.max(maxX, p.ox + p.gx);
    minY = Math.min(minY, p.oy);
    maxY = Math.max(maxY, p.oy + p.gz);
    minZ = Math.min(minZ, p.oz);
    maxZ = Math.max(maxZ, p.oz + p.gy);
  }
  const widthSCU = maxX - minX;
  const depthSCU = maxZ - minZ;
  const heightSCU = maxY - minY;

  return {
    boundingVolume: widthSCU * depthSCU * heightSCU,
    groupWidthSCU: widthSCU,
    groupDepthSCU: depthSCU,
    groupHeightSCU: heightSCU,
    positions: placements.map((p) => ({
      hi: p.hi,
      // Position hold center relative to group's left-front-bottom corner
      pos: [
        (p.ox - minX + p.gx / 2) * SCU_UNIT,
        (p.oy - minY + p.gz / 2) * SCU_UNIT,
        (p.oz - minZ + p.gy / 2) * SCU_UNIT,
      ] as [number, number, number],
      dims: [
        p.cells.x * SCU_UNIT,
        p.cells.z * SCU_UNIT,
        p.cells.y * SCU_UNIT,
      ] as [number, number, number],
      rotation: p.rotation,
      gridX: p.cells.x,
      gridY: p.cells.y,
      gridZ: p.cells.z,
    })),
  };
}

const UNTURNED: [number, number, number, number] = [0, 0, 0, 1];

// A group the hull export placed sits as it does in the ship, each hold turned
// as it is there; any other is set out in a row, plainly not where its holds
// are.
function arrangeHoldGroup(
  cargoHolds: CargoHold[],
  group: CargoHoldGroup,
): ArrangeResult {
  const dims = group.holdIndices.map((hi) => {
    const h = cargoHolds[hi];
    return {
      hi,
      x: Math.floor(h.dimensions.x / SCU_UNIT),
      y: Math.floor(h.dimensions.y / SCU_UNIT),
      z: Math.floor(h.dimensions.z / SCU_UNIT),
    };
  });

  if (group.placed) {
    return placementsToResult(
      dims.map((d) => {
        const { centre, extent, rotation } = holdPlacement(cargoHolds[d.hi])!;
        return {
          hi: d.hi,
          ox: (centre[0] - extent[0] / 2) / SCU_UNIT,
          oy: (centre[1] - extent[1] / 2) / SCU_UNIT,
          oz: (centre[2] - extent[2] / 2) / SCU_UNIT,
          gx: extent[0] / SCU_UNIT,
          gy: extent[2] / SCU_UNIT,
          gz: extent[1] / SCU_UNIT,
          cells: d,
          rotation,
        };
      }),
    );
  }

  let ox = 0;
  return placementsToResult(
    dims.map((d) => {
      const placement = {
        hi: d.hi,
        ox,
        oy: 0,
        oz: 0,
        gx: d.x,
        gy: d.y,
        gz: d.z,
        cells: d,
        rotation: UNTURNED,
      };
      ox += d.x;
      return placement;
    }),
  );
}

const isPreviewMode = computed(
  () =>
    !isMultiShipMode.value &&
    !props.cargoHolds?.length &&
    props.containerRequests.length > 0,
);

// Containers that say what they are stand in stacks of their own; the rest
// stand together in one, as square on the floor as it gets.
const stacked = computed(() =>
  isPreviewMode.value ? stackContainers(props.containerRequests) : undefined,
);

// Preview layout: render containers without cargo holds
const previewContainers = computed<PlacedContainer[]>(() =>
  (stacked.value?.containers ?? []).map((container) => ({
    ...container,
    color: container.color ?? containerColor(container.size),
  })),
);

const previewGeometry = computed(() => {
  if (!isPreviewMode.value || previewContainers.value.length === 0) return null;

  let maxX = 0;
  let maxY = 0;
  let maxZ = 0;

  for (const c of previewContainers.value) {
    maxX = Math.max(maxX, Math.abs(c.position[0]) + c.dimensions[0] / 2);
    maxY = Math.max(maxY, c.position[1] + c.dimensions[1] / 2);
    maxZ = Math.max(maxZ, Math.abs(c.position[2]) + c.dimensions[2] / 2);
  }

  return {
    totalWidth: maxX * 2,
    maxY: maxY,
    maxZ: maxZ * 2,
  };
});

const previewTotalSCU = computed(() => {
  let total = 0;
  for (const req of props.containerRequests) {
    total += req.size * req.quantity;
  }
  return total;
});

// A size's colour means nothing where the goods bring their own.
const coloredBySize = computed(
  () => !props.containerRequests.some(({ color }) => color),
);

// Several commodities may travel in containers of one size.
const previewCounts = computed(() => {
  const counts = new Map<number, number>();
  for (const { size, quantity } of props.containerRequests) {
    counts.set(size, (counts.get(size) ?? 0) + quantity);
  }
  return [...counts].sort(([a], [b]) => b - a);
});

// Every container asked for, largest first.
const containersOf = (requests: ContainerRequest[]) =>
  requests
    .flatMap(({ size, quantity, commodity, item, color, positionId }) =>
      Array.from({ length: quantity }, () => ({
        size,
        commodity,
        item,
        color,
        positionId,
      })),
    )
    .sort((a, b) => b.size - a.size);

const packResult = computed<PackResult>(() => {
  if (!props.cargoHolds?.length) {
    return { groups: [], grids: [], placed: {}, notPlaced: {} };
  }

  const keys = holdKeys(props.cargoHolds);

  const holdGroups = groupCargoHolds(props.cargoHolds);

  // Position groups along X, holds tiled within group to minimize bounding volume
  const groupGapSCU = 2; // 2 SCU gap between groups
  let groupOffsetX = 0; // in SCU units

  const groups: HoldGroupLayout[] = [];
  const holdGridsByIndex: (HoldGrid | null)[] = new Array(
    props.cargoHolds.length,
  ).fill(null);
  const layoutsByIndex: (HoldLayout | null)[] = new Array(
    props.cargoHolds.length,
  ).fill(null);

  const placed: Record<number, number> = {};
  const notPlaced: Record<number, number> = {};

  // Pre-calculate group layouts with optimal 2D arrangement
  const groupInfos: {
    arrangement: ArrangeResult;
    group: (typeof holdGroups)[number];
  }[] = [];

  let totalSceneWidthSCU = 0;
  for (const group of holdGroups) {
    const arrangement = arrangeHoldGroup(props.cargoHolds, group);
    groupInfos.push({ arrangement, group });
    totalSceneWidthSCU += arrangement.groupWidthSCU;
  }
  totalSceneWidthSCU += (holdGroups.length - 1) * groupGapSCU;
  // Use Math.floor so hold edges land on integer SCU grid lines
  const sceneOffsetX = -Math.floor(totalSceneWidthSCU / 2);

  for (const { arrangement, group } of groupInfos) {
    const zOffsetSCU = -Math.floor(arrangement.groupDepthSCU / 2);
    const groupPos: [number, number, number] = [
      (sceneOffsetX + groupOffsetX) * SCU_UNIT,
      0,
      zOffsetSCU * SCU_UNIT,
    ];
    groupOffsetX += arrangement.groupWidthSCU + groupGapSCU;

    const holdLayouts: HoldLayout[] = [];

    for (const p of arrangement.positions) {
      const {
        hi,
        pos: holdPos,
        dims: dims3d,
        rotation,
        gridX,
        gridY,
        gridZ,
      } = p;

      const hg: HoldGrid = {
        key: keys[hi],
        hold: props.cargoHolds[hi],
        holdPosition: holdPos,
        gridX,
        gridY,
        gridZ,
        maxSize: props.cargoHolds[hi].maxContainerSize?.size || 32,
        occupied: new Uint8Array(gridX * gridY * gridZ),
      };
      holdGridsByIndex[hi] = hg;

      const layout: HoldLayout = {
        holdIndex: hi,
        dimensions: dims3d,
        position: holdPos,
        rotation,
        containers: [],
      };
      layoutsByIndex[hi] = layout;
      holdLayouts.push(layout);
    }

    groups.push({
      key: group.key,
      label: group.label,
      position: groupPos,
      holds: holdLayouts,
    });
  }

  const { pinned, remaining } = pinPlacements(
    props.placements,
    props.containerRequests,
    holdGridsByIndex,
  );

  for (const { holdIndex, spot, request } of pinned) {
    const container = standAt(
      { size: request.size, ...spot },
      props.cargoHolds[holdIndex],
      layoutsByIndex[holdIndex]!,
    );
    placed[request.size] = (placed[request.size] || 0) + 1;
    container.nth = placed[request.size];
    container.commodity = request.commodity;
    container.item = request.item;
    container.color = request.color ?? container.color;
    container.positionId = request.positionId;
  }

  // Build a list of individual containers to place (largest first)
  const containersToPlace = containersOf(remaining);

  // Sort hold indices by volume (ascending) so containers go into smallest fitting hold first
  const holdIndicesByVolume = holdGridsByIndex
    .map((hg, hi) => ({ hi, volume: hg ? hg.hold.capacity : 0 }))
    .filter((h) => holdGridsByIndex[h.hi] !== null)
    .sort((a, b) => a.volume - b.volume)
    .map((h) => h.hi);

  // Pack containers across all holds (largest container first, smallest hold first)
  for (const {
    size: containerSize,
    commodity,
    item,
    color,
    positionId,
  } of containersToPlace) {
    const def = containerDef({ size: containerSize, item });
    if (!def) {
      notPlaced[containerSize] = (notPlaced[containerSize] || 0) + 1;
      continue;
    }

    let wasPlaced = false;

    for (const hi of holdIndicesByVolume) {
      const hg = holdGridsByIndex[hi];
      const layout = layoutsByIndex[hi];
      if (!hg || !layout) continue;

      if (def.size > hg.maxSize) continue;

      const result = tryPlaceOne(def, hg, layout);
      if (result) {
        wasPlaced = true;
        placed[containerSize] = (placed[containerSize] || 0) + 1;
        const container = layout.containers[layout.containers.length - 1];
        container.nth = placed[containerSize];
        container.commodity = commodity;
        container.item = item;
        container.color = color ?? container.color;
        container.positionId = positionId;
        break;
      }
    }

    if (!wasPlaced) {
      notPlaced[containerSize] = (notPlaced[containerSize] || 0) + 1;
    }
  }

  return { groups, grids: holdGridsByIndex, placed, notPlaced };
});

type HoldGrid = HoldGridState & {
  hold: CargoHold;
  holdPosition: [number, number, number];
};

function tryPlaceOne(
  def: (typeof CONTAINER_DEFS)[number],
  hg: HoldGrid,
  layout: HoldLayout,
): boolean {
  const { gridX, gridY, gridZ, occupied, hold } = hg;
  const spot = placeInGrid(def, gridX, gridY, gridZ, occupied);
  if (!spot) return false;

  standAt(spot, hold, layout);

  return true;
}

// A spot's centre and size in the scene, about the hold's centre. Cargo
// (x, y, z) is (x, z, y) in the scene.
function spotInHold(spot: Spot, hold: CargoHold) {
  const dims = [spot.cx, spot.cy, spot.cz].map((cells) => cells * SCU_UNIT);
  const centre = [
    spot.x * SCU_UNIT + dims[0] / 2 - hold.dimensions.x / 2,
    spot.y * SCU_UNIT + dims[1] / 2 - hold.dimensions.y / 2,
    spot.z * SCU_UNIT + dims[2] / 2 - hold.dimensions.z / 2,
  ];

  return {
    position: [centre[0], centre[2], centre[1]] as [number, number, number],
    dimensions: [dims[0], dims[2], dims[1]] as [number, number, number],
  };
}

// Draws a container at its cells in a hold.
function standAt(
  spot: ContainerPlacement,
  hold: CargoHold,
  layout: HoldLayout,
): PlacedContainer {
  const { size, x: gx, y: gy, z: gz, cx, cy, cz } = spot;
  const { position, dimensions } = spotInHold(spot, hold);

  const container: PlacedContainer = {
    size,
    spot: { x: gx, y: gy, z: gz, cx, cy, cz },
    position,
    dimensions,
    color: containerColor(size),
  };
  layout.containers.push(container);

  return container;
}

const groupLayouts = computed(() => packResult.value.groups);

// Multi-ship: pack each ship independently, position side by side
type ShipPackResult = {
  shipIndex: number;
  name: string;
  color: string;
  groups: HoldGroupLayout[];
  placed: Record<number, number>;
  notPlaced: Record<number, number>;
  totalSCU: number;
  maxContainerSize: number;
  packedSCU: number;
  notPlacedSCU: number;
  sceneOffset: [number, number, number];
  // Bounding dimensions for this ship's holds (in world units)
  boundingWidth: number;
  boundingDepth: number;
  boundingHeight: number;
};

function packSingleShip(
  cargoHolds: CargoHold[],
  containerRequests: ContainerRequest[],
): PackResult {
  if (!cargoHolds.length) {
    return { groups: [], grids: [], placed: {}, notPlaced: {} };
  }

  const containersToPlace = containersOf(containerRequests);

  const holdGroups = groupCargoHolds(cargoHolds);
  const groupGapSCU = 2;
  let groupOffsetX = 0;

  const groups: HoldGroupLayout[] = [];
  const holdGridsByIndex: (HoldGrid | null)[] = new Array(
    cargoHolds.length,
  ).fill(null);
  const layoutsByIndex: (HoldLayout | null)[] = new Array(
    cargoHolds.length,
  ).fill(null);
  const placed: Record<number, number> = {};
  const notPlaced: Record<number, number> = {};

  const groupInfos: {
    arrangement: ArrangeResult;
    group: (typeof holdGroups)[number];
  }[] = [];

  for (const group of holdGroups) {
    const arrangement = arrangeHoldGroup(cargoHolds, group);
    groupInfos.push({ arrangement, group });
  }

  // Position hold groups starting at x=0 (left-aligned), centered on Z
  for (const { arrangement, group } of groupInfos) {
    const zOffsetSCU = -Math.floor(arrangement.groupDepthSCU / 2);
    const groupPos: [number, number, number] = [
      groupOffsetX * SCU_UNIT,
      0,
      zOffsetSCU * SCU_UNIT,
    ];
    groupOffsetX += arrangement.groupWidthSCU + groupGapSCU;

    const holdLayouts: HoldLayout[] = [];

    for (const p of arrangement.positions) {
      const {
        hi,
        pos: holdPos,
        dims: dims3d,
        rotation,
        gridX,
        gridY,
        gridZ,
      } = p;
      const hg: HoldGrid = {
        key: String(hi),
        hold: cargoHolds[hi],
        holdPosition: holdPos,
        gridX,
        gridY,
        gridZ,
        maxSize: cargoHolds[hi].maxContainerSize?.size || 32,
        occupied: new Uint8Array(gridX * gridY * gridZ),
      };
      holdGridsByIndex[hi] = hg;

      const layout: HoldLayout = {
        holdIndex: hi,
        dimensions: dims3d,
        position: holdPos,
        rotation,
        containers: [],
      };
      layoutsByIndex[hi] = layout;
      holdLayouts.push(layout);
    }

    groups.push({
      key: group.key,
      label: group.label,
      position: groupPos,
      holds: holdLayouts,
    });
  }

  const holdIndicesByVolume = holdGridsByIndex
    .map((hg, hi) => ({ hi, volume: hg ? hg.hold.capacity : 0 }))
    .filter((h) => holdGridsByIndex[h.hi] !== null)
    .sort((a, b) => a.volume - b.volume)
    .map((h) => h.hi);

  for (const {
    size: containerSize,
    commodity,
    item,
    color,
  } of containersToPlace) {
    const def = containerDef({ size: containerSize, item });
    if (!def) {
      notPlaced[containerSize] = (notPlaced[containerSize] || 0) + 1;
      continue;
    }

    let wasPlaced = false;
    for (const hi of holdIndicesByVolume) {
      const hg = holdGridsByIndex[hi];
      const layout = layoutsByIndex[hi];
      if (!hg || !layout) continue;

      const maxSize = hg.hold.maxContainerSize?.size || 32;
      if (def.size > maxSize) continue;

      const result = tryPlaceOne(def, hg, layout);
      if (result) {
        wasPlaced = true;
        placed[containerSize] = (placed[containerSize] || 0) + 1;
        const container = layout.containers[layout.containers.length - 1];
        container.nth = placed[containerSize];
        container.commodity = commodity;
        container.item = item;
        container.color = color ?? container.color;
        break;
      }
    }

    if (!wasPlaced) {
      notPlaced[containerSize] = (notPlaced[containerSize] || 0) + 1;
    }
  }

  return { groups, grids: holdGridsByIndex, placed, notPlaced };
}

// Per-ship drag offsets (user-dragged positions)
const shipDragOffsets = ref<Map<number, [number, number, number]>>(new Map());

const multiShipPackResults = computed<ShipPackResult[]>(() => {
  if (!isMultiShipMode.value) return [];

  const results: ShipPackResult[] = [];
  const shipGapSCU = 4;
  let shipOffsetX = 0;

  // First pass: compute each ship's pack result and bounding box
  const shipInfos: {
    result: PackResult;
    widthSCU: number;
    depthSCU: number;
    heightSCU: number;
  }[] = [];

  let totalWidthSCU = 0;
  for (const ship of props.ships) {
    const result = packSingleShip(ship.cargoHolds, props.containerRequests);

    const holdGroups = groupCargoHolds(ship.cargoHolds);
    const groupGapSCU = 2;
    let widthSCU = 0;
    let maxHeightSCU = 0;
    let maxDepthSCU = 0;

    for (const group of holdGroups) {
      const arr = arrangeHoldGroup(ship.cargoHolds, group);
      widthSCU += arr.groupWidthSCU;
      maxHeightSCU = Math.max(maxHeightSCU, arr.groupHeightSCU);
      maxDepthSCU = Math.max(maxDepthSCU, arr.groupDepthSCU);
    }
    widthSCU += Math.max(0, holdGroups.length - 1) * groupGapSCU;

    shipInfos.push({
      result,
      widthSCU: widthSCU || 2,
      depthSCU: maxDepthSCU || 2,
      heightSCU: maxHeightSCU || 2,
    });
    totalWidthSCU += (widthSCU || 2) + shipGapSCU;
  }
  totalWidthSCU -= shipGapSCU;

  const startX = -Math.floor(totalWidthSCU / 2);

  for (let i = 0; i < props.ships.length; i++) {
    const ship = props.ships[i];
    const info = shipInfos[i];

    const sceneOffset: [number, number, number] = [
      (startX + shipOffsetX) * SCU_UNIT,
      0,
      0,
    ];

    let packedSCU = 0;
    for (const [size, count] of Object.entries(info.result.placed)) {
      packedSCU += Number(size) * count;
    }
    let notPlacedSCU = 0;
    for (const [size, count] of Object.entries(info.result.notPlaced)) {
      notPlacedSCU += Number(size) * count;
    }

    results.push({
      shipIndex: i,
      name: ship.name,
      color: ship.color,
      groups: info.result.groups,
      placed: info.result.placed,
      notPlaced: info.result.notPlaced,
      totalSCU: ship.cargoHolds.reduce((sum, h) => sum + h.capacity, 0),
      maxContainerSize: Math.max(
        ...ship.cargoHolds.map((h) => h.maxContainerSize?.size || 0),
      ),
      packedSCU,
      notPlacedSCU,
      sceneOffset,
      boundingWidth: info.widthSCU * SCU_UNIT,
      boundingDepth: info.depthSCU * SCU_UNIT,
      boundingHeight: info.heightSCU * SCU_UNIT,
    });

    shipOffsetX += info.widthSCU + shipGapSCU;
  }

  return results;
});

// By its count rather than its place: a load packed anew moves its containers,
// and only those added to it are new.
const containerKey = (
  shipIndex: number,
  shipName: string | undefined,
  { size, nth }: PlacedContainer,
) => [shipIndex, shipName ?? "", size, nth].join("|");

// A container shown on its own moves along as others join it.
const previewKey = ({ size }: PlacedContainer, index: number) =>
  ["preview", size, index].join("|");

// In the order they are loaded: hold by hold, from the floor up.
const loadOf = (
  groups: HoldGroupLayout[],
  ship: number,
  name: string | undefined,
): LoadedContainer[] =>
  groups
    .flatMap((group) => group.holds)
    .flatMap((layout) =>
      [...layout.containers]
        .sort(
          (a, b) =>
            a.position[1] -
              a.dimensions[1] / 2 -
              (b.position[1] - b.dimensions[1] / 2) ||
            a.position[2] - b.position[2] ||
            a.position[0] - b.position[0],
        )
        .map((container) => ({
          key: containerKey(ship, name, container),
          size: container.size,
          commodity: container.commodity,
          item: container.item,
          ship,
        })),
    );

const load = computed<LoadedContainer[]>(() => {
  if (isPreviewMode.value) {
    return previewContainers.value.map((container, index) => ({
      key: previewKey(container, index),
      size: container.size,
      commodity: container.commodity,
      item: container.item,
      ship: 0,
    }));
  }

  if (isMultiShipMode.value) {
    return multiShipPackResults.value.flatMap(({ groups, shipIndex, name }) =>
      loadOf(groups, shipIndex, name),
    );
  }

  return loadOf(groupLayouts.value, 0, props.ships[0]?.name);
});

const modelledLoad = computed(() =>
  webglSupported.value && !lowPower.value ? drawnAsModels(load.value) : [],
);

const drawsModels = computed(() => modelledLoad.value.length > 0);

const { lookOf, loading: looksLoading } = useCargoContainers(drawsModels);

// A container's pictures and stock models only suit a box of its own shape.
const looksContained = ({
  size,
  item,
}: Pick<PlacedContainer, "size" | "item">) =>
  !item ||
  CONTAINER_DEFS.some(
    (def) =>
      def.size === size &&
      def.x === item.cells.x &&
      def.y === item.cells.y &&
      def.z === item.cells.z,
  );

const lookFor = ({
  key,
  size,
  commodity,
  item,
}: LoadedContainer): ContainerLook | undefined => {
  const { id, modelUrl, frameUrl } = item ?? {};

  if (id && modelUrl) {
    return {
      id,
      url: () => Promise.resolve(modelUrl),
      frameUrl,
      keepsShape: true,
    };
  }

  return looksContained({ size, item })
    ? lookOf(size, key, commodity)
    : undefined;
};

// A weak device draws every container as a plain box in its colour.
const skinSize = (container: Pick<PlacedContainer, "size" | "item">) =>
  !lowPower.value && looksContained(container) ? container.size : 0;

// Each container's look, by its key.
const loadLooks = computed(() => {
  const looks = new Map<string, ContainerLook>();
  if (!drawsModels.value || looksLoading.value) return looks;

  for (const container of modelledLoad.value) {
    const look = lookFor(container);
    if (look) looks.set(container.key, look);
  }

  return looks;
});

const { models: containerModels, ready: modelsReady } = useContainerModels(
  () => [
    ...new Map(
      [...loadLooks.value.values()].map((look) => [look.id, look]),
    ).values(),
  ],
  () => drawsModels.value && looksLoading.value,
);

const modelOf = (key: string) => {
  const look = loadLooks.value.get(key);

  return look && containerModels.value[look.id];
};

const {
  airborne,
  step: stepLoading,
  refresh: refreshLoading,
} = useContainerLoading(
  () => load.value,
  () => modelsReady.value,
);

// Nothing lands without a canvas to draw it.
const onItsWay = (ship: number) =>
  webglSupported.value ? (airborne.value[ship] ?? 0) : 0;

const containerInstances = createContainerInstances();
provide(containerInstancesKey, containerInstances);
onBeforeUnmount(() => containerInstances.dispose());

const ContainerLoading = defineComponent({
  setup() {
    const { onBeforeRender } = useLoop();
    const { scene } = useTres();

    onBeforeRender(({ delta }) => {
      stepLoading(scene.value, delta);
      containerInstances.update(scene.value);
    });

    return () => null;
  },
});

// Camera based on hold geometry only (not affected by container changes)
const holdGeometry = computed(() => {
  if (isMultiShipMode.value) {
    if (!multiShipPackResults.value.length) return null;
    let totalWidth = 0;
    let maxY = 0;
    let maxZ = 0;
    for (const s of multiShipPackResults.value) {
      totalWidth += s.boundingWidth;
      maxY = Math.max(maxY, s.boundingHeight);
      maxZ = Math.max(maxZ, s.boundingDepth);
    }
    const shipGapSCU = 4;
    totalWidth +=
      (multiShipPackResults.value.length - 1) * shipGapSCU * SCU_UNIT;
    return { totalWidth, maxY: maxY * SCU_UNIT, maxZ: maxZ * SCU_UNIT };
  }

  if (!props.cargoHolds?.length) return null;

  const holdGroups = groupCargoHolds(props.cargoHolds);
  const groupGapSCU = 2;
  let totalWidthSCU = 0;
  let maxY = 0;
  let maxZ = 0;

  for (const group of holdGroups) {
    const arr = arrangeHoldGroup(props.cargoHolds, group);
    totalWidthSCU += arr.groupWidthSCU;
    maxY = Math.max(maxY, arr.groupHeightSCU * SCU_UNIT);
    maxZ = Math.max(maxZ, arr.groupDepthSCU * SCU_UNIT);
  }
  totalWidthSCU += (holdGroups.length - 1) * groupGapSCU;

  const totalWidth = totalWidthSCU * SCU_UNIT;
  return { totalWidth, maxY, maxZ };
});

const sceneCenter = computed<[number, number, number]>(() => {
  const g = previewGeometry.value || holdGeometry.value;
  if (!g) return [0, 0, 0];
  return [0, g.maxY / 2, 0];
});

const canvasElement = ref<HTMLElement>();
const { width: canvasWidth, height: canvasHeight } =
  useElementSize(canvasElement);

// The field of view is set upright, so a canvas taller than it is wide sees
// less across than up and needs the camera further back. In tenths, so that a
// phone's toolbar sliding away does not move the camera from under someone.
const narrowness = computed(() => {
  if (!canvasWidth.value || !canvasHeight.value) return 1;

  const needed = (0.75 * canvasHeight.value) / canvasWidth.value;

  return Math.max(1, Math.round(needed * 10) / 10);
});

const cameraPosition = computed<[number, number, number]>(() => {
  const g = previewGeometry.value || holdGeometry.value;
  if (!g) return [10, 10, 10];

  // Use diagonal of bounding box for distance, with FOV-aware scaling
  const diagonal = Math.sqrt(g.totalWidth ** 2 + g.maxY ** 2 + g.maxZ ** 2);
  const distance = Math.max(diagonal * 2, 5) * narrowness.value;

  return [-distance * 0.35, distance * 0.3, distance * 0.45];
});

// Built once per colour and size rather than on every render: each call
// uploads a new buffer to the GPU, and three never frees one on its own.
const containerEdgeMaterials = new Map<string, LineBasicMaterial>();

const containerEdgeMaterial = (color: string) => {
  let material = containerEdgeMaterials.get(color);

  if (!material) {
    material = new LineBasicMaterial({ color: new Color(color), linewidth: 1 });
    containerEdgeMaterials.set(color, material);
  }

  return material;
};

const edgesGeometries = new Map<string, EdgesGeometry>();

const createEdgesGeometry = (dims: [number, number, number]) => {
  const key = dims.join("x");
  let geometry = edgesGeometries.get(key);

  if (!geometry) {
    const box = new BoxGeometry(...dims);
    geometry = new EdgesGeometry(box);
    box.dispose();
    edgesGeometries.set(key, geometry);
  }

  return geometry;
};

// A hold's outline is drawn as screen-space fat lines: WebGL renders a
// LineBasicMaterial one pixel wide whatever its linewidth, and at that width an
// empty hold disappeared into the floor grid.
const HOLD_OUTLINE_WIDTH = 2.5;

const holdOutlineMaterials = new Map<string, LineMaterial>();

const holdOutlineMaterial = (color: string) => {
  let material = holdOutlineMaterials.get(color);

  if (!material) {
    material = new LineMaterial({
      color: new Color(color).getHex(),
      linewidth: HOLD_OUTLINE_WIDTH,
      worldUnits: false,
    });
    holdOutlineMaterials.set(color, material);
  }

  return material;
};

const holdMarkings = new Map<string, HoldMarking>();

const holdMarking = (
  key: string,
  dims: [number, number, number],
  color: string,
) => {
  const cacheKey = `${key}:${dims.join("x")}:${color}`;
  let cached = holdMarkings.get(cacheKey);

  if (!cached) {
    cached = buildHoldMarking(dims, color, holdOutlineMaterial(color));
    holdMarkings.set(cacheKey, cached);
  }

  return cached.marking;
};

const disposeSceneCaches = () => {
  for (const { dispose } of holdMarkings.values()) dispose();

  for (const cache of [
    holdOutlineMaterials,
    containerEdgeMaterials,
    edgesGeometries,
  ]) {
    for (const item of cache.values()) {
      item.dispose();
    }
  }

  holdMarkings.clear();
  holdOutlineMaterials.clear();
  containerEdgeMaterials.clear();
  edgesGeometries.clear();
};

// Markings are keyed by ship position and colour, which removing a ship
// reshuffles, so the cache is dropped whenever the ships themselves change.
watch([() => props.ships, () => props.cargoHolds], disposeSceneCaches);

onBeforeUnmount(disposeSceneCaches);

const singleShipColor = computed(() => props.ships[0]?.color ?? SHIP_COLORS[0]);

// Fat lines size themselves from the viewport, which only the render loop knows.
const outlineResolution = new Vector2();

const OutlineResolution = defineComponent({
  setup() {
    const { onBeforeRender } = useLoop();

    onBeforeRender(({ renderer }) => {
      if (!renderer) return;

      renderer.getSize(outlineResolution);

      for (const material of holdOutlineMaterials.values()) {
        material.resolution.copy(outlineResolution);
      }
    });

    return () => null;
  },
});

const gridFadeDistance = computed(() => {
  const g = previewGeometry.value || holdGeometry.value;
  if (!g) return 20;
  const sceneSize = Math.max(g.totalWidth, g.maxZ);
  return sceneSize + 8 * SCU_UNIT;
});

// Stats
const totalSCU = computed(() => {
  return props.cargoHolds.reduce((sum, hold) => sum + hold.capacity, 0);
});

const maxContainerSize = computed(() => {
  return Math.max(
    ...props.cargoHolds.map((h) => h.maxContainerSize?.size || 0),
  );
});

const containerCounts = computed(() => packResult.value.placed);

const packedSCU = computed(() => {
  let total = 0;
  for (const [size, count] of Object.entries(containerCounts.value)) {
    total += Number(size) * count;
  }
  return total;
});

const notPlacedCounts = computed(() => packResult.value.notPlaced);

const hasNotPlaced = computed(() =>
  Object.values(notPlacedCounts.value).some((v) => v > 0),
);

const notPlacedSCU = computed(() => {
  let total = 0;
  for (const [size, count] of Object.entries(notPlacedCounts.value)) {
    total += Number(size) * count;
  }
  return total;
});

const hasStats = computed(
  () =>
    isMultiShipMode.value || !!props.cargoHolds.length || isPreviewMode.value,
);

// On a phone the stats fold down to a line per ship over the canvas, so the
// canvas can take the whole screen, and open in a sheet from there.
const [DefineStats, ReuseStats] = createReusableTemplate();

const summaries = computed(() => {
  if (isMultiShipMode.value) {
    return multiShipPackResults.value.map((result) => ({
      ship: result.shipIndex,
      name: result.name,
      color: result.color,
      packed: result.packedSCU - onItsWay(result.shipIndex),
      capacity: result.totalSCU,
      overflow: result.notPlacedSCU > 0,
    }));
  }

  if (isPreviewMode.value || !props.cargoHolds.length) return [];

  return [
    {
      ship: 0,
      name: props.ships[0]?.name,
      color: singleShipColor.value,
      packed: packedSCU.value - onItsWay(0),
      capacity: totalSCU.value,
      overflow: hasNotPlaced.value,
    },
  ];
});

// Snapshot camera position/target so they only update when the geometry
// actually changes, not on every container re-pack (which would reset
// the user's orbit).
const snappedCameraPosition = ref<[number, number, number]>([10, 10, 10]);
const snappedSceneCenter = ref<[number, number, number]>([0, 0, 0]);

const arraysEqual = (
  a: [number, number, number],
  b: [number, number, number],
) => a[0] === b[0] && a[1] === b[1] && a[2] === b[2];

watch(
  cameraPosition,
  (pos) => {
    if (!arraysEqual(pos, snappedCameraPosition.value)) {
      snappedCameraPosition.value = pos;
      // A fresh array, as the controls move their own target and one that
      // looks unchanged would not be set on them again.
      snappedSceneCenter.value = [...sceneCenter.value];
    }
  },
  { immediate: true },
);

watch(
  sceneCenter,
  (center) => {
    if (!arraysEqual(center, snappedSceneCenter.value)) {
      snappedSceneCenter.value = center;
    }
  },
  { immediate: true },
);

const canvasKey = ref(0);
const resetCamera = () => {
  snappedCameraPosition.value = cameraPosition.value;
  snappedSceneCenter.value = sceneCenter.value;
  // The remounted canvas disposes everything in the old scene, cached
  // objects included, so it starts from fresh ones.
  disposeSceneCaches();
  refreshLoading();
  canvasKey.value++;
};

// Drag support for multi-ship mode
const isDragging = ref(false);
const shipGroupRefs = ref<Map<number, Group>>(new Map());
const setShipGroupRef = (el: unknown, shipIndex: number) => {
  if (el) {
    shipGroupRefs.value.set(shipIndex, el as Group);
  } else {
    shipGroupRefs.value.delete(shipIndex);
  }
};

const shipGroupsForDrag = computed(() =>
  multiShipPackResults.value.map((s) => ({
    ref: shipGroupRefs.value.get(s.shipIndex) || null,
    shipIndex: s.shipIndex,
  })),
);

const getShipPosition = (
  shipResult: ShipPackResult,
): [number, number, number] => {
  const drag = shipDragOffsets.value.get(shipResult.shipIndex);
  if (!drag) return shipResult.sceneOffset;
  return [
    shipResult.sceneOffset[0] + drag[0],
    shipResult.sceneOffset[1] + drag[1],
    shipResult.sceneOffset[2] + drag[2],
  ];
};

const onDragStart = (_shipIndex: number) => {
  isDragging.value = true;
};

const onDragMove = (shipIndex: number, offset: [number, number, number]) => {
  shipDragOffsets.value = new Map(shipDragOffsets.value);
  shipDragOffsets.value.set(shipIndex, offset);
};

const onDragEnd = (_shipIndex: number) => {
  isDragging.value = false;
};

const canArrange = computed(
  () =>
    props.arrangeable &&
    !isMultiShipMode.value &&
    !isPreviewMode.value &&
    props.cargoHolds.length > 0,
);

const arranging = ref(false);

watch(canArrange, (can) => {
  if (!can) arranging.value = false;
});

// The crate under the pointer that a press would pick up.
const hovered = ref<{ holdIndex: number; containerIndex: number }>();

watch(arranging, (on) => {
  if (!on) hovered.value = undefined;
});

// Not reactive: the template sets these on every render, and a drag only
// needs them once it starts.
const holdGroups = new Map<number, Group>();
const setHoldRef = (el: unknown, holdIndex: number) => {
  if (el) holdGroups.set(holdIndex, el as Group);
  else holdGroups.delete(holdIndex);
};

const layoutsOfHolds = computed(() =>
  groupLayouts.value.flatMap(({ holds }) => holds),
);

const arrangeHolds = computed<ArrangeHold[]>(() =>
  layoutsOfHolds.value.flatMap((layout) => {
    const grid = packResult.value.grids[layout.holdIndex];

    return grid
      ? [
          {
            holdIndex: layout.holdIndex,
            group: () => holdGroups.get(layout.holdIndex) ?? null,
            dimensions: grid.hold.dimensions,
            grid,
            containers: layout.containers,
          },
        ]
      : [];
  }),
);

type Lifted = {
  holdIndex: number;
  container: PlacedContainer;
  def: { size: number; x: number; y: number; z: number };
  rotated: boolean;
  cell?: { holdIndex: number; x: number; y: number };
  target?: { holdIndex: number; spot: Spot; fits: boolean };
};

const lifted = ref<Lifted>();

const aim = () => {
  const drag = lifted.value;
  if (!drag?.cell) return;

  const grid = packResult.value.grids[drag.cell.holdIndex];
  if (!grid) return;

  // Its own cells are free while it is in the air.
  const occupied = grid.occupied.slice();
  const from = packResult.value.grids[drag.holdIndex];
  if (drag.cell.holdIndex === drag.holdIndex && from && drag.container.spot) {
    occupy(drag.container.spot, from.gridX, from.gridY, occupied, 0);
  }

  const pinned = new Uint8Array(grid.occupied.length);
  const layout = layoutsOfHolds.value.find(
    ({ holdIndex }) => holdIndex === drag.cell!.holdIndex,
  );
  for (const container of layout?.containers ?? []) {
    if (!container.positionId || !container.spot) continue;
    if (
      layout!.holdIndex === drag.holdIndex &&
      sameSpot(container.spot, drag.container.spot)
    )
      continue;

    occupy(container.spot, grid.gridX, grid.gridY, pinned);
  }

  const { spot, fits } = landingSpot(
    drag.cell,
    orientation(drag.def, drag.rotated),
    { ...grid, occupied },
    (candidate) => restsOnPinned(candidate, grid, pinned),
  );

  drag.target = {
    holdIndex: drag.cell.holdIndex,
    spot,
    fits: fits && drag.def.size <= grid.maxSize,
  };
};

const onArrangePick = (holdIndex: number, containerIndex: number) => {
  const layout = layoutsOfHolds.value.find(
    (hold) => hold.holdIndex === holdIndex,
  );
  const container = layout?.containers[containerIndex];
  const def = container && containerDef(container);
  if (!container?.spot || !def) return;

  isDragging.value = true;
  lifted.value = {
    holdIndex,
    container,
    def,
    rotated: isRotated(def, container.spot),
  };
};

const onArrangeMove = (holdIndex: number, cell: { x: number; y: number }) => {
  if (!lifted.value) return;

  lifted.value.cell = { holdIndex, ...cell };
  aim();
};

// The crate let go last, to turn where it stands.
const lastMoved = ref<{ holdIndex: number; spot: Spot }>();

const turnLifted = () => {
  if (lifted.value) {
    lifted.value.rotated = !lifted.value.rotated;
    aim();
    return;
  }

  const last = lastMoved.value;
  const layout = last
    ? layoutsOfHolds.value.find(({ holdIndex }) => holdIndex === last.holdIndex)
    : undefined;
  const index =
    layout?.containers.findIndex(({ spot }) => sameSpot(spot, last!.spot)) ??
    -1;
  const grid = layout && packResult.value.grids[layout.holdIndex];
  if (!layout || !grid || index < 0) return;
  // Not with another crate standing on it.
  if (!liftable(layout.containers[index].spot!, grid)) return;

  onArrangePick(layout.holdIndex, index);
  const drag = lifted.value as Lifted | undefined;
  const spot = layout.containers[index].spot!;
  if (!drag) return;

  drag.rotated = !drag.rotated;
  drag.cell = {
    holdIndex: layout.holdIndex,
    x: spot.x + spot.cx / 2,
    y: spot.y + spot.cy / 2,
  };
  aim();
  onArrangeDrop();
};

// Every crate of a position where it stands now, the moved one where it was
// let go: what the player sees is what is kept.
const onArrangeDrop = () => {
  const drag = lifted.value;
  lifted.value = undefined;
  isDragging.value = false;

  if (!drag?.target?.fits) return;

  // Found again by where it stood: the layout may have been packed anew while
  // it was in the air.
  const source = layoutsOfHolds.value.find(
    ({ holdIndex }) => holdIndex === drag.holdIndex,
  );
  if (
    !source?.containers.some(({ spot }) => sameSpot(spot, drag.container.spot))
  )
    return;

  lastMoved.value = {
    holdIndex: drag.target.holdIndex,
    spot: drag.target.spot,
  };

  const names = holdKeys(props.cargoHolds);
  const placements = layoutsOfHolds.value.flatMap((layout) =>
    layout.containers.flatMap((container): PinnedPlacement[] => {
      const def = containerDef(container);
      if (!container.positionId || !container.spot || !def) return [];

      const moved =
        layout.holdIndex === drag.holdIndex &&
        sameSpot(container.spot, drag.container.spot);
      const holdIndex = moved ? drag.target!.holdIndex : layout.holdIndex;
      const spot = moved ? drag.target!.spot : container.spot;

      return [
        {
          positionId: container.positionId,
          hold: names[holdIndex],
          x: spot.x,
          y: spot.y,
          z: spot.z,
          rotated: isRotated(def, spot),
          size: container.size,
        },
      ];
    }),
  );

  emit("arrange", placements);
};

const onArrangeKey = (event: KeyboardEvent) => {
  if (lifted.value && event.key.toLowerCase() === "r") turnLifted();
};

onMounted(() => window.addEventListener("keydown", onArrangeKey));
onBeforeUnmount(() => window.removeEventListener("keydown", onArrangeKey));

const ghost = computed(() => {
  const target = lifted.value?.target;
  if (!target) return undefined;

  return {
    holdIndex: target.holdIndex,
    fits: target.fits,
    ...spotInHold(target.spot, props.cargoHolds[target.holdIndex]),
  };
});

const hoverHighlight = computed(() => {
  const target = hovered.value;
  if (!target || lifted.value) return undefined;

  const container = layoutsOfHolds.value.find(
    ({ holdIndex }) => holdIndex === target.holdIndex,
  )?.containers[target.containerIndex];
  if (!container) return undefined;

  return {
    holdIndex: target.holdIndex,
    position: container.position,
    // A hair larger, so it shows over the crate's own faces.
    dimensions: container.dimensions.map((side) => side + 0.04) as [
      number,
      number,
      number,
    ],
  };
});

const hoverGeometry = computed(() => {
  const dims = hoverHighlight.value?.dimensions;

  return dims ? new BoxGeometry(...dims) : undefined;
});

watch(hoverGeometry, (_, previous) => previous?.dispose());

const ghostMaterials = {
  hover: new MeshBasicMaterial({
    color: "#2196f3",
    transparent: true,
    opacity: 0.4,
    depthWrite: false,
  }),
  fits: new MeshBasicMaterial({
    color: "#4caf50",
    transparent: true,
    opacity: 0.45,
    depthWrite: false,
  }),
  blocked: new MeshBasicMaterial({
    color: "#f44336",
    transparent: true,
    opacity: 0.45,
    depthWrite: false,
  }),
};

const ghostGeometry = computed(() => {
  const dims = ghost.value?.dimensions;

  return dims ? new BoxGeometry(...dims) : undefined;
});

watch(ghostGeometry, (_, previous) => previous?.dispose());

onBeforeUnmount(() => {
  ghostGeometry.value?.dispose();
  hoverGeometry.value?.dispose();
  ghostMaterials.hover.dispose();
  ghostMaterials.fits.dispose();
  ghostMaterials.blocked.dispose();
});

const resetArrangement = () => emit("arrange", []);
</script>

<template>
  <div
    class="cargo-grid-viewer"
    :class="{
      'cargo-grid-viewer--compact': compact,
      'cargo-grid-viewer--mobile': mobile,
    }"
    data-test="cargo-grid-viewer"
  >
    <DefineStats>
      <!-- Single-ship stats -->
      <div
        v-if="!isMultiShipMode && (cargoHolds.length || isPreviewMode)"
        class="cargo-grid-viewer__multi-stats"
        data-test="cargo-grid-viewer-stats"
      >
        <div class="cargo-grid-viewer__ship-stats">
          <div v-if="isPreviewMode" class="cargo-grid-viewer__stats">
            <div class="cargo-grid-viewer__stat">
              <span class="cargo-grid-viewer__stat-label">{{
                t("labels.cargoGridViewer.totalCargo")
              }}</span>
              <span class="cargo-grid-viewer__stat-value"
                >{{ previewTotalSCU }} SCU</span
              >
            </div>
            <div
              v-for="[size, quantity] in previewCounts"
              :key="`preview-stat-${size}`"
              class="cargo-grid-viewer__stat"
            >
              <span
                v-if="coloredBySize"
                class="cargo-grid-viewer__stat-color"
                :style="{ backgroundColor: containerColor(Number(size)) }"
              />
              <span class="cargo-grid-viewer__stat-label">{{ size }} SCU</span>
              <span class="cargo-grid-viewer__stat-value"
                >&times;{{ quantity }}</span
              >
            </div>
          </div>
          <template v-else>
            <div
              v-if="ships.length === 1"
              class="cargo-grid-viewer__ship-stats-header"
            >
              <span
                class="cargo-grid-viewer__stat-color"
                :style="{ backgroundColor: ships[0].color }"
              />
              <router-link
                v-if="ships[0].route"
                :to="ships[0].route"
                class="cargo-grid-viewer__ship-stats-name"
              >
                {{ ships[0].name }}
              </router-link>
              <span v-else class="cargo-grid-viewer__ship-stats-name">
                {{ ships[0].name }}
              </span>
              <Btn
                :variant="mobile ? BtnVariantsEnum.BARE : undefined"
                @click="emit('fillHold', 0)"
              >
                {{ t("labels.cargoGridViewer.fillHold") }}
              </Btn>
            </div>
            <div class="cargo-grid-viewer__stats">
              <div class="cargo-grid-viewer__stat">
                <span class="cargo-grid-viewer__stat-label">{{
                  t("labels.cargoGridViewer.capacity")
                }}</span>
                <span class="cargo-grid-viewer__stat-value"
                  >{{ totalSCU }} SCU</span
                >
              </div>
              <div class="cargo-grid-viewer__stat">
                <span class="cargo-grid-viewer__stat-label">{{
                  t("labels.cargoGridViewer.maxContainerSize")
                }}</span>
                <span class="cargo-grid-viewer__stat-value"
                  >{{ maxContainerSize }} SCU</span
                >
              </div>
              <div class="cargo-grid-viewer__stat">
                <span class="cargo-grid-viewer__stat-label">{{
                  t("labels.cargoGridViewer.packed")
                }}</span>
                <span class="cargo-grid-viewer__stat-value"
                  >{{ packedSCU - onItsWay(0) }} SCU</span
                >
              </div>
              <div
                v-for="(count, size) in containerCounts"
                :key="size"
                class="cargo-grid-viewer__stat"
              >
                <span
                  v-if="coloredBySize"
                  class="cargo-grid-viewer__stat-color"
                  :style="{ backgroundColor: containerColor(Number(size)) }"
                />
                <span class="cargo-grid-viewer__stat-label"
                  >{{ size }} SCU</span
                >
                <span class="cargo-grid-viewer__stat-value"
                  >&times;{{ count }}</span
                >
              </div>
              <template v-if="hasNotPlaced">
                <div
                  class="cargo-grid-viewer__stat cargo-grid-viewer__stat--warning"
                >
                  <span class="cargo-grid-viewer__stat-label">{{
                    t("labels.cargoGridViewer.didNotFit")
                  }}</span>
                  <span class="cargo-grid-viewer__stat-value"
                    >{{ notPlacedSCU }} SCU</span
                  >
                </div>
                <div
                  v-for="(count, size) in notPlacedCounts"
                  :key="`np-${size}`"
                  class="cargo-grid-viewer__stat cargo-grid-viewer__stat--warning"
                >
                  <span class="cargo-grid-viewer__stat-label"
                    >{{ size }} SCU</span
                  >
                  <span class="cargo-grid-viewer__stat-value"
                    >&times;{{ count }}</span
                  >
                </div>
              </template>
            </div>
          </template>
        </div>
      </div>

      <!-- Multi-ship per-ship stats -->
      <div
        v-if="isMultiShipMode"
        class="cargo-grid-viewer__multi-stats"
        data-test="cargo-grid-viewer-multi-stats"
      >
        <div
          v-for="shipResult in multiShipPackResults"
          :key="`stats-${shipResult.shipIndex}`"
          class="cargo-grid-viewer__ship-stats"
        >
          <div class="cargo-grid-viewer__ship-stats-header">
            <span
              class="cargo-grid-viewer__stat-color"
              :style="{ backgroundColor: shipResult.color }"
            />
            <router-link
              v-if="props.ships[shipResult.shipIndex]?.route"
              :to="props.ships[shipResult.shipIndex].route!"
              class="cargo-grid-viewer__ship-stats-name"
            >
              {{ shipResult.name }}
            </router-link>
            <span v-else class="cargo-grid-viewer__ship-stats-name">
              {{ shipResult.name }}
            </span>
            <Btn
              :variant="mobile ? BtnVariantsEnum.BARE : undefined"
              @click="emit('fillHold', shipResult.shipIndex)"
            >
              {{ t("labels.cargoGridViewer.fillHold") }}
            </Btn>
          </div>
          <div class="cargo-grid-viewer__stats">
            <div class="cargo-grid-viewer__stat">
              <span class="cargo-grid-viewer__stat-label">{{
                t("labels.cargoGridViewer.capacity")
              }}</span>
              <span class="cargo-grid-viewer__stat-value"
                >{{ shipResult.totalSCU }} SCU</span
              >
            </div>
            <div class="cargo-grid-viewer__stat">
              <span class="cargo-grid-viewer__stat-label">{{
                t("labels.cargoGridViewer.maxContainerSize")
              }}</span>
              <span class="cargo-grid-viewer__stat-value"
                >{{ shipResult.maxContainerSize }} SCU</span
              >
            </div>
            <div class="cargo-grid-viewer__stat">
              <span class="cargo-grid-viewer__stat-label">{{
                t("labels.cargoGridViewer.packed")
              }}</span>
              <span class="cargo-grid-viewer__stat-value"
                >{{ shipResult.packedSCU - onItsWay(shipResult.shipIndex) }}
                SCU</span
              >
            </div>
            <div
              v-for="(count, size) in shipResult.placed"
              :key="`ship-${shipResult.shipIndex}-placed-${size}`"
              class="cargo-grid-viewer__stat"
            >
              <span
                v-if="coloredBySize"
                class="cargo-grid-viewer__stat-color"
                :style="{ backgroundColor: containerColor(Number(size)) }"
              />
              <span class="cargo-grid-viewer__stat-label">{{ size }} SCU</span>
              <span class="cargo-grid-viewer__stat-value"
                >&times;{{ count }}</span
              >
            </div>
            <template
              v-if="
                Object.values(shipResult.notPlaced).some((v: number) => v > 0)
              "
            >
              <div
                class="cargo-grid-viewer__stat cargo-grid-viewer__stat--warning"
              >
                <span class="cargo-grid-viewer__stat-label">{{
                  t("labels.cargoGridViewer.didNotFit")
                }}</span>
                <span class="cargo-grid-viewer__stat-value"
                  >{{ shipResult.notPlacedSCU }} SCU</span
                >
              </div>
              <div
                v-for="(count, size) in shipResult.notPlaced"
                :key="`ship-${shipResult.shipIndex}-np-${size}`"
                class="cargo-grid-viewer__stat cargo-grid-viewer__stat--warning"
              >
                <span class="cargo-grid-viewer__stat-label"
                  >{{ size }} SCU</span
                >
                <span class="cargo-grid-viewer__stat-value"
                  >&times;{{ count }}</span
                >
              </div>
            </template>
          </div>
        </div>
      </div>
      <div v-if="$slots.details" class="cargo-grid-viewer__details">
        <slot name="details" />
      </div>
    </DefineStats>
    <div
      ref="canvasElement"
      class="cargo-grid-viewer__canvas"
      :class="{
        'cargo-grid-viewer__canvas--grab': hoverHighlight,
        'cargo-grid-viewer__canvas--grabbing': lifted,
      }"
    >
      <Btn
        v-if="webglSupported"
        class="cargo-grid-viewer__reset"
        @click="resetCamera"
      >
        <i class="fa-light fa-crosshairs" />
      </Btn>
      <div
        v-if="webglSupported && canArrange"
        class="cargo-grid-viewer__arrange"
        data-test="cargo-grid-viewer-arrange"
      >
        <template v-if="arranging">
          <Btn
            :size="BtnSizesEnum.SM"
            :disabled="!lifted && !lastMoved"
            data-test="cargo-grid-viewer-arrange-turn"
            @click="turnLifted"
          >
            <i class="fa-light fa-rotate-right" />
            {{ t("labels.cargoGridViewer.arrange.turn") }}
          </Btn>
          <Btn
            :size="BtnSizesEnum.SM"
            :disabled="!placements.length"
            data-test="cargo-grid-viewer-arrange-reset"
            @click="resetArrangement"
          >
            {{ t("labels.cargoGridViewer.arrange.reset") }}
          </Btn>
          <Btn
            :size="BtnSizesEnum.SM"
            data-test="cargo-grid-viewer-arrange-done"
            @click="arranging = false"
          >
            {{ t("labels.cargoGridViewer.arrange.done") }}
          </Btn>
          <p class="cargo-grid-viewer__arrange-hint">
            {{ t("labels.cargoGridViewer.arrange.hint") }}
          </p>
        </template>
        <Btn
          v-else
          :size="BtnSizesEnum.SM"
          data-test="cargo-grid-viewer-arrange-start"
          @click="arranging = true"
        >
          <i class="fa-light fa-hand" />
          {{ t("labels.cargoGridViewer.arrange.start") }}
        </Btn>
      </div>
      <TresCanvas
        v-if="webglSupported"
        :key="canvasKey"
        :clear-alpha="0"
        :shadows="!mobile"
        :dpr="dpr"
        :power-preference="powerPreference"
        alpha
        :on-error="
          (e: Error) => console.error('CargoGridViewer render error:', e)
        "
      >
        <TresPerspectiveCamera
          :position="snappedCameraPosition"
          :args="[45, 1, 0.1, 1000]"
        />
        <OrbitControls
          :target="snappedSceneCenter"
          :auto-rotate="false"
          :enable-rotate="!isDragging"
          :enable-zoom="!isDragging"
          :zoom-speed="0.5"
          :zoom-to-cursor="true"
          :enable-pan="!isDragging"
          enable-damping
          :damping-factor="0.25"
          make-default
        />

        <TresAmbientLight :intensity="mobile ? 0.7 : 0.4" />
        <TresDirectionalLight
          :position="[10, 20, 10]"
          :intensity="0.8"
          :cast-shadow="!mobile"
        />

        <OutlineResolution />
        <ContainerLoading />
        <primitive :object="containerInstances.group" :dispose="null" />
        <ModelLighting :models="Object.values(containerModels)" />

        <!-- SCU floor grid -->
        <Grid
          :args="[10, 10]"
          :position="[0, -0.01, 0]"
          cell-color="#666666"
          :cell-size="1.25"
          :cell-thickness="1.5"
          section-color="#555555"
          :section-size="3.75"
          :section-thickness="1.5"
          :infinite-grid="true"
          :fade-from="0"
          :fade-distance="gridFadeDistance"
          :fade-strength="2"
        />

        <!-- Preview mode: containers without holds -->
        <template v-if="isPreviewMode">
          <CargoGridViewerContainer
            v-for="(container, cIdx) in previewContainers"
            :key="previewKey(container, cIdx)"
            :container-key="previewKey(container, cIdx)"
            :size="skinSize(container)"
            :position="container.position"
            :dimensions="container.dimensions"
            :color="container.color"
            :edges="createEdgesGeometry(container.dimensions)"
            :model="modelOf(previewKey(container, cIdx))"
            :edge-material="containerEdgeMaterial(container.color)"
          />
          <Html
            v-for="stack in stacked?.stacks ?? []"
            :key="`stack-${stack.label}`"
            :position="stack.position"
            :z-index-range="[100, 0]"
            center
          >
            <span class="cargo-grid-viewer__stack-label">{{
              stack.label
            }}</span>
          </Html>
        </template>

        <CargoGridArrangeHandler
          v-if="canArrange && arranging"
          :holds="arrangeHolds"
          :enabled="arranging"
          @pick="onArrangePick"
          @move="onArrangeMove"
          @drop="onArrangeDrop"
          @hover="hovered = $event"
        />

        <!-- Drag handler for multi-ship mode -->
        <CargoGridDragHandler
          v-if="isMultiShipMode"
          :ship-groups="shipGroupsForDrag"
          :enabled="isMultiShipMode"
          @drag-start="onDragStart"
          @drag-move="onDragMove"
          @drag-end="onDragEnd"
        />

        <!-- Multi-ship mode -->
        <template v-if="isMultiShipMode">
          <TresGroup
            v-for="shipResult in multiShipPackResults"
            :ref="(el: unknown) => setShipGroupRef(el, shipResult.shipIndex)"
            :key="`ship-${shipResult.shipIndex}`"
            :position="getShipPosition(shipResult)"
          >
            <!-- Ship label (Html from cientos) -->
            <!-- Capped well below the modal layer: cientos defaults the range to
                 16777271, which floats the label over dialogs and overlays. It
                 only ever has to clear the canvas it labels. -->
            <Html
              :position="[0, shipResult.boundingHeight + 1, 0]"
              :z-index-range="[100, 0]"
              center
            >
              <span
                class="cargo-grid-viewer__ship-label"
                :style="{ color: shipResult.color }"
              >
                {{ shipResult.name }}
              </span>
            </Html>

            <!-- Hold groups for this ship -->
            <TresGroup
              v-for="group in shipResult.groups"
              :key="`group-${shipResult.shipIndex}-${group.key}`"
              :position="group.position"
            >
              <TresGroup
                v-for="layout in group.holds"
                :key="`hold-${shipResult.shipIndex}-${layout.holdIndex}`"
                :position="layout.position"
                :quaternion="layout.rotation"
              >
                <!-- Hold wireframe in ship color -->
                <primitive
                  :object="
                    holdMarking(
                      `${shipResult.shipIndex}-${layout.holdIndex}`,
                      layout.dimensions,
                      shipResult.color,
                    )
                  "
                />

                <!-- Containers inside hold -->
                <CargoGridViewerContainer
                  v-for="container in layout.containers"
                  :key="
                    containerKey(
                      shipResult.shipIndex,
                      shipResult.name,
                      container,
                    )
                  "
                  :container-key="
                    containerKey(
                      shipResult.shipIndex,
                      shipResult.name,
                      container,
                    )
                  "
                  :size="skinSize(container)"
                  :position="container.position"
                  :dimensions="container.dimensions"
                  :color="container.color"
                  :edges="createEdgesGeometry(container.dimensions)"
                  :model="
                    modelOf(
                      containerKey(
                        shipResult.shipIndex,
                        shipResult.name,
                        container,
                      ),
                    )
                  "
                  :edge-material="containerEdgeMaterial(container.color)"
                />
              </TresGroup>
            </TresGroup>
          </TresGroup>
        </template>

        <!-- Single-ship Cargo Hold Groups -->
        <template v-else-if="!isPreviewMode">
          <TresGroup
            v-for="group in groupLayouts"
            :key="`group-${group.key}`"
            :position="group.position"
          >
            <!-- Individual holds within group -->
            <TresGroup
              v-for="layout in group.holds"
              :key="`hold-${layout.holdIndex}`"
              :ref="(el: unknown) => setHoldRef(el, layout.holdIndex)"
              :position="layout.position"
              :quaternion="layout.rotation"
            >
              <TresMesh
                v-if="
                  hoverHighlight &&
                  hoverHighlight.holdIndex === layout.holdIndex
                "
                :position="hoverHighlight.position"
                :geometry="hoverGeometry"
                :material="ghostMaterials.hover"
                :render-order="10"
              />

              <TresMesh
                v-if="ghost && ghost.holdIndex === layout.holdIndex"
                :position="ghost.position"
                :geometry="ghostGeometry"
                :material="
                  ghost.fits ? ghostMaterials.fits : ghostMaterials.blocked
                "
                :render-order="10"
              />

              <!-- Hold wireframe outline -->
              <primitive
                :object="
                  holdMarking(
                    `single-${layout.holdIndex}`,
                    layout.dimensions,
                    singleShipColor,
                  )
                "
              />

              <!-- Containers inside hold -->
              <CargoGridViewerContainer
                v-for="container in layout.containers"
                :key="containerKey(0, ships[0]?.name, container)"
                :container-key="containerKey(0, ships[0]?.name, container)"
                :size="skinSize(container)"
                :position="container.position"
                :dimensions="container.dimensions"
                :color="container.color"
                :edges="createEdgesGeometry(container.dimensions)"
                :model="modelOf(containerKey(0, ships[0]?.name, container))"
                :edge-material="containerEdgeMaterial(container.color)"
              />
            </TresGroup>
          </TresGroup>
        </template>
      </TresCanvas>
      <WebglFallback v-else />
    </div>

    <div
      v-if="mobile && (hasStats || $slots.details)"
      class="cargo-grid-viewer__bar"
      data-test="cargo-grid-viewer-sheet"
    >
      <div class="cargo-grid-viewer__summaries">
        <div
          v-for="summary in summaries"
          :key="`summary-${summary.ship}`"
          class="cargo-grid-viewer__summary"
          :class="{ 'cargo-grid-viewer__summary--overflow': summary.overflow }"
        >
          <span
            class="cargo-grid-viewer__stat-color"
            :style="{ backgroundColor: summary.color }"
          />
          <span v-if="summary.name" class="cargo-grid-viewer__summary-name">
            {{ summary.name }}
          </span>
          <span v-else class="cargo-grid-viewer__stat-label">
            {{ t("labels.cargoGridViewer.packed") }}
          </span>
          <span class="cargo-grid-viewer__stat-value">
            {{ summary.packed }} / {{ summary.capacity }} SCU
          </span>
          <Btn
            v-if="ships.length"
            class="cargo-grid-viewer__summary-fill"
            :size="BtnSizesEnum.SM"
            :variant="BtnVariantsEnum.BARE"
            data-test="cargo-grid-viewer-summary-fill"
            @click="emit('fillHold', summary.ship)"
          >
            {{ t("labels.cargoGridViewer.fillHold") }}
          </Btn>
        </div>
        <span
          v-if="isPreviewMode"
          class="cargo-grid-viewer__summary cargo-grid-viewer__stat-value"
        >
          {{ previewTotalSCU }} SCU
        </span>
      </div>
      <div class="cargo-grid-viewer__sheet-toggle">
        <Popover :label="t('labels.cargoGridViewer.details')" click-toggles>
          <Btn
            :size="BtnSizesEnum.SM"
            :variant="BtnVariantsEnum.BARE"
            :aria-label="t('labels.cargoGridViewer.details')"
            data-test="cargo-grid-viewer-sheet-toggle"
          >
            <i class="fa-light fa-chevron-up" />
          </Btn>
          <template #content>
            <div
              class="cargo-grid-viewer__sheet"
              data-test="cargo-grid-viewer-sheet-content"
            >
              <h3 class="cargo-grid-viewer__sheet-title">
                {{ t("labels.cargoGridViewer.details") }}
              </h3>
              <ReuseStats />
            </div>
          </template>
        </Popover>
      </div>
    </div>
    <ReuseStats v-else />
  </div>
</template>

<style lang="scss" scoped>
@import "index";
</style>
