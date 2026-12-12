<script lang="ts">
export default {
  name: "CargoGridArrangeHandler",
};
</script>

<script lang="ts" setup>
import { useLoop, useTres } from "@tresjs/core";
import {
  Box3,
  Matrix4,
  Plane,
  Ray,
  Raycaster,
  Vector2,
  Vector3,
  type Object3D,
} from "three";
import { SCU_UNIT } from "./constants";
import { liftable, type HoldGridState, type Spot } from "./arrangement";

export type ArrangeHold = {
  holdIndex: number;
  group: () => Object3D | null;
  // In metres along the hold's length, width and height.
  dimensions: { x: number; y: number; z: number };
  grid: HoldGridState;
  containers: {
    position: [number, number, number];
    dimensions: [number, number, number];
    positionId?: string;
    spot?: Spot;
  }[];
};

type Props = {
  holds: ArrangeHold[];
  enabled: boolean;
};

const props = defineProps<Props>();

const emit = defineEmits<{
  pick: [holdIndex: number, containerIndex: number];
  move: [holdIndex: number, cell: { x: number; y: number }];
  drop: [];
  hover: [target?: { holdIndex: number; containerIndex: number }];
}>();

const { camera, renderer } = useTres();

const raycaster = new Raycaster();
const pointer = new Vector2();
let dragging = false;
let lastHold: number | undefined;

const canvasOf = (): HTMLCanvasElement | null => {
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  const r = renderer as any;
  return r?.value?.domElement || r?.domElement || null;
};

const rayAt = (event: { clientX: number; clientY: number }) => {
  const canvas = canvasOf();
  if (!canvas || !camera.value) return undefined;

  const rect = canvas.getBoundingClientRect();
  pointer.x = ((event.clientX - rect.left) / rect.width) * 2 - 1;
  pointer.y = -((event.clientY - rect.top) / rect.height) * 2 + 1;
  raycaster.setFromCamera(pointer, camera.value);

  return raycaster.ray;
};

// The ray in a hold's own frame, where its containers are laid out.
const localRay = (ray: Ray, group: Object3D) => {
  group.updateWorldMatrix(true, false);

  return ray
    .clone()
    .applyMatrix4(new Matrix4().copy(group.matrixWorld).invert());
};

const worldDistance = (ray: Ray, group: Object3D, local: Vector3) =>
  local.clone().applyMatrix4(group.matrixWorld).distanceTo(ray.origin);

// The nearest crate under the pointer that can be picked up.
const liftableAt = (ray: Ray) => {
  let nearest:
    | { holdIndex: number; containerIndex: number; distance: number }
    | undefined;

  for (const hold of props.holds) {
    const group = hold.group();
    if (!group) continue;

    const local = localRay(ray, group);

    hold.containers.forEach((container, containerIndex) => {
      if (!container.positionId || !container.spot) return;
      if (!liftable(container.spot, hold.grid)) return;

      const box = new Box3().setFromCenterAndSize(
        new Vector3(...container.position),
        new Vector3(...container.dimensions),
      );
      const hit = local.intersectBox(box, new Vector3());
      if (!hit) return;

      const distance = worldDistance(ray, group, hit);
      if (!nearest || distance < nearest.distance) {
        nearest = { holdIndex: hold.holdIndex, containerIndex, distance };
      }
    });
  }

  return nearest;
};

let hovered: { holdIndex: number; containerIndex: number } | undefined;

const setHovered = (next?: { holdIndex: number; containerIndex: number }) => {
  if (
    hovered?.holdIndex === next?.holdIndex &&
    hovered?.containerIndex === next?.containerIndex
  )
    return;

  hovered = next && {
    holdIndex: next.holdIndex,
    containerIndex: next.containerIndex,
  };
  emit("hover", hovered);
};

const onPointerDown = (event: PointerEvent) => {
  if (!props.enabled || event.button > 0) return;

  const ray = rayAt(event);
  if (!ray) return;

  const nearest = liftableAt(ray);
  if (!nearest) return;

  // Ahead of the orbit controls, which would turn the view instead.
  event.stopPropagation();
  event.preventDefault();

  setHovered(undefined);
  resting = undefined;
  dragging = true;
  lastHold = nearest.holdIndex;
  emit("pick", nearest.holdIndex, nearest.containerIndex);
  onPointerMove(event);
};

// How high the crates in a column of cells reach.
const columnHeight = (
  { gridX, gridY, gridZ, occupied }: HoldGridState,
  x: number,
  y: number,
) => {
  for (let z = gridZ - 1; z >= 0; z--) {
    if (occupied[x + y * gridX + z * gridX * gridY]) return z + 1;
  }

  return 0;
};

/**
 * Where the pointer meets the top of what stands in a hold, in cells along its
 * length and width: from the highest layer down, the first one whose cell is
 * exactly that high. Over a tall stack the floor below the pointer lies well
 * behind what the player is looking at.
 */
const floorCell = (ray: Ray, hold: ArrangeHold, group: Object3D) => {
  const local = localRay(ray, group);
  const { gridX, gridY, gridZ } = hold.grid;
  let floorHit: Vector3 | undefined;

  for (let level = gridZ; level >= 0; level--) {
    const plane = new Plane(
      new Vector3(0, 1, 0),
      hold.dimensions.z / 2 - level * SCU_UNIT,
    );
    const hit = local.intersectPlane(plane, new Vector3());
    if (!hit) continue;

    const x = (hit.x + hold.dimensions.x / 2) / SCU_UNIT;
    const y = (hit.z + hold.dimensions.y / 2) / SCU_UNIT;
    if (level === 0) floorHit = hit;

    const inside = x >= 0 && y >= 0 && x < gridX && y < gridY;
    if (
      !inside ||
      columnHeight(hold.grid, Math.floor(x), Math.floor(y)) !== level
    )
      continue;

    return {
      cell: { x, y },
      distance: worldDistance(ray, group, hit),
    };
  }

  if (!floorHit) return undefined;

  return {
    cell: {
      x: (floorHit.x + hold.dimensions.x / 2) / SCU_UNIT,
      y: (floorHit.z + hold.dimensions.y / 2) / SCU_UNIT,
    },
    distance: worldDistance(ray, group, floorHit),
  };
};

// Where the pointer last rested over the canvas. The view and the crates can
// move under a still pointer, so the crate below it is found again each frame.
let resting: { clientX: number; clientY: number } | undefined;

const hoverAgain = () => {
  const ray = props.enabled && resting ? rayAt(resting) : undefined;
  setHovered(ray && liftableAt(ray));
};

const onHover = (event: PointerEvent) => {
  // Not while a button is held: that turns the view.
  const over =
    event.buttons === 0 && !!canvasOf()?.contains(event.target as Node);
  resting = over
    ? { clientX: event.clientX, clientY: event.clientY }
    : undefined;
  hoverAgain();
};

const { onBeforeRender } = useLoop();
onBeforeRender(() => {
  if (!dragging) hoverAgain();
});

const onPointerMove = (event: PointerEvent) => {
  if (!dragging) {
    onHover(event);
    return;
  }

  const ray = rayAt(event);
  if (!ray) return;

  let best:
    | { holdIndex: number; cell: { x: number; y: number }; distance: number }
    | undefined;

  for (const hold of props.holds) {
    const group = hold.group();
    if (!group) continue;

    const found = floorCell(ray, hold, group);
    if (!found) continue;

    const { cell, distance } = found;
    const inside =
      cell.x >= 0 &&
      cell.y >= 0 &&
      cell.x <= hold.grid.gridX &&
      cell.y <= hold.grid.gridY;

    if (inside && (!best || distance < best.distance)) {
      best = { holdIndex: hold.holdIndex, cell, distance };
    }
  }

  if (!best && lastHold !== undefined) {
    const hold = props.holds.find(({ holdIndex }) => holdIndex === lastHold);
    const group = hold?.group();
    const found = hold && group && floorCell(ray, hold, group);
    if (found) best = { holdIndex: lastHold, ...found };
  }

  if (!best) return;

  lastHold = best.holdIndex;
  emit("move", best.holdIndex, best.cell);
};

const onPointerUp = () => {
  if (!dragging) return;

  dragging = false;
  lastHold = undefined;
  emit("drop");
};

let target: HTMLElement | null = null;

onMounted(() => {
  target = canvasOf()?.parentElement ?? null;
  target?.addEventListener("pointerdown", onPointerDown, { capture: true });
  window.addEventListener("pointermove", onPointerMove);
  window.addEventListener("pointerup", onPointerUp);
  window.addEventListener("pointercancel", onPointerUp);
});

onUnmounted(() => {
  target?.removeEventListener("pointerdown", onPointerDown, { capture: true });
  window.removeEventListener("pointermove", onPointerMove);
  window.removeEventListener("pointerup", onPointerUp);
  window.removeEventListener("pointercancel", onPointerUp);
});
</script>

<template>
  <!-- Renderless: picks up and moves crates inside the canvas -->
</template>
