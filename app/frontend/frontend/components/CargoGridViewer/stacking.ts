import {
  SCU_UNIT,
  placeInGrid,
  type ContainerPlacement,
} from "@/shared/utils/CargoContainers";
import {
  containerDef,
  type ContainerRequest,
  type GridItem,
} from "./constants";

export type StackedContainer = {
  size: number;
  commodity?: string;
  item?: GridItem;
  color?: string;
  position: [number, number, number];
  dimensions: [number, number, number];
};

export type Stack = {
  label: string;
  // Above its highest container.
  position: [number, number, number];
};

const MAX_HEIGHT = 4;
// Cells left free between two stacks.
const AISLE = 2;

type Packed = {
  label: string;
  width: number;
  depth: number;
  height: number;
  boxes: (ContainerPlacement & {
    commodity?: string;
    item?: GridItem;
    color?: string;
  })[];
};

// As square on the floor as its longest container allows, grown until
// everything fits under the maximum height.
const packStack = (label: string, requests: ContainerRequest[]): Packed => {
  const boxes = requests
    .flatMap(({ size, quantity, commodity, item, color }) => {
      const def = containerDef({ size, item });

      return def
        ? Array.from({ length: quantity }, () => ({
            def,
            commodity,
            item,
            color,
          }))
        : [];
    })
    .sort((a, b) => b.def.size - a.def.size);

  // An item can stand taller than a stack of containers is let grow.
  const maxHeight = Math.max(MAX_HEIGHT, ...boxes.map(({ def }) => def.z));
  const scu = boxes.reduce((sum, { def }) => sum + def.size, 0);
  const longest = Math.max(1, ...boxes.map(({ def }) => def.x));
  const floor = Math.ceil(scu / maxHeight);

  let width = longest;
  while (width * width < floor) width += longest;

  let depth = Math.max(1, ...boxes.map(({ def }) => def.y));
  while (width * depth < floor) depth += 1;

  for (;;) {
    const occupied = new Uint8Array(width * depth * maxHeight);
    const placed: Packed["boxes"] = [];

    for (const { def, commodity, item, color } of boxes) {
      const spot = placeInGrid(def, width, depth, maxHeight, occupied);
      if (!spot) break;

      placed.push({ ...spot, commodity, item, color });
    }

    if (placed.length === boxes.length) {
      return {
        label,
        width,
        depth,
        height: Math.max(0, ...placed.map(({ z, cz }) => z + cz)),
        boxes: placed,
      };
    }

    depth += 1;
  }
};

// One stack per label, set out in rows on the floor about its middle.
export const stackContainers = (requests: ContainerRequest[]) => {
  const byLabel = new Map<string, ContainerRequest[]>();
  for (const request of requests) {
    if (request.quantity <= 0) continue;

    const label = request.label ?? "";
    byLabel.set(label, [...(byLabel.get(label) ?? []), request]);
  }

  const packed = [...byLabel]
    .map(([label, group]) => packStack(label, group))
    .sort((a, b) => b.depth - a.depth || b.width - a.width);

  const area = packed.reduce(
    (sum, { width, depth }) => sum + (width + AISLE) * (depth + AISLE),
    0,
  );
  const rowWidth = Math.max(
    Math.ceil(Math.sqrt(area) * 1.4),
    ...packed.map(({ width }) => width),
  );

  let x = 0;
  let y = 0;
  let rowDepth = 0;
  let totalWidth = 0;

  const corners = packed.map(({ width, depth }) => {
    if (x > 0 && x + width > rowWidth) {
      x = 0;
      y += rowDepth + AISLE;
      rowDepth = 0;
    }

    const corner = { x, y };
    totalWidth = Math.max(totalWidth, x + width);
    rowDepth = Math.max(rowDepth, depth);
    x += width + AISLE;

    return corner;
  });

  // Whole cells, so the containers sit on the lines of the floor grid.
  const offsetX = -Math.floor(totalWidth / 2);
  const offsetY = -Math.floor((y + rowDepth) / 2);

  const containers: StackedContainer[] = [];
  const stacks: Stack[] = [];

  packed.forEach(({ label, width, depth, height, boxes }, index) => {
    const left = corners[index].x + offsetX;
    const front = corners[index].y + offsetY;

    for (const box of boxes) {
      containers.push({
        size: box.size,
        commodity: box.commodity,
        item: box.item,
        color: box.color,
        position: [
          (left + box.x + box.cx / 2) * SCU_UNIT,
          (box.z + box.cz / 2) * SCU_UNIT,
          (front + box.y + box.cy / 2) * SCU_UNIT,
        ],
        dimensions: [box.cx * SCU_UNIT, box.cz * SCU_UNIT, box.cy * SCU_UNIT],
      });
    }

    if (label) {
      stacks.push({
        label,
        position: [
          (left + width / 2) * SCU_UNIT,
          (height + 0.8) * SCU_UNIT,
          (front + depth / 2) * SCU_UNIT,
        ],
      });
    }
  });

  return { containers, stacks };
};
