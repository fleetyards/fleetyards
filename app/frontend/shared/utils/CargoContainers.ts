export const SCU_UNIT = 1.25;

// Length, width and height in SCU cells, height last.
export const CONTAINER_DEFS = [
  { size: 32, x: 8, y: 2, z: 2 },
  { size: 24, x: 6, y: 2, z: 2 },
  { size: 16, x: 4, y: 2, z: 2 },
  { size: 8, x: 2, y: 2, z: 2 },
  { size: 4, x: 2, y: 2, z: 1 },
  { size: 2, x: 2, y: 1, z: 1 },
  { size: 1, x: 1, y: 1, z: 1 },
];

export const CONTAINER_COLORS: Record<number, string> = {
  1: "#4fc3f7",
  2: "#81c784",
  4: "#fff176",
  8: "#ffb74d",
  16: "#ff8a65",
  24: "#ba68c8",
  32: "#e57373",
};

// A container's corner cell in the grid and its extent in cells.
export type ContainerPlacement = {
  size: number;
  x: number;
  y: number;
  z: number;
  cx: number;
  cy: number;
  cz: number;
};

type Spot = Omit<ContainerPlacement, "size">;

const cellIndex =
  (gridX: number, gridY: number) => (x: number, y: number, z: number) =>
    x + y * gridX + z * gridX * gridY;

// Whether a container may stand at a spot: inside the grid, on nothing else,
// and on the floor or wholly on what is below it, never with part of it over
// a gap.
export const spotFits = (
  { x, y, z, cx, cy, cz }: Spot,
  gridX: number,
  gridY: number,
  gridZ: number,
  occupied: Uint8Array,
) => {
  if (x < 0 || y < 0 || z < 0) return false;
  if (x + cx > gridX || y + cy > gridY || z + cz > gridZ) return false;

  const idx = cellIndex(gridX, gridY);

  for (let dz = 0; dz < cz; dz++) {
    for (let dy = 0; dy < cy; dy++) {
      for (let dx = 0; dx < cx; dx++) {
        if (occupied[idx(x + dx, y + dy, z + dz)]) return false;
      }
    }
  }

  if (z === 0) return true;

  for (let dy = 0; dy < cy; dy++) {
    for (let dx = 0; dx < cx; dx++) {
      if (!occupied[idx(x + dx, y + dy, z - 1)]) return false;
    }
  }

  return true;
};

// Marks the cells a container takes up, or frees them again.
export const occupy = (
  { x, y, z, cx, cy, cz }: Spot,
  gridX: number,
  gridY: number,
  occupied: Uint8Array,
  value: 0 | 1 = 1,
) => {
  const idx = cellIndex(gridX, gridY);

  for (let dz = 0; dz < cz; dz++) {
    for (let dy = 0; dy < cy; dy++) {
      for (let dx = 0; dx < cx; dx++) {
        occupied[idx(x + dx, y + dy, z + dz)] = value;
      }
    }
  }
};

// The ways a container stands on the floor: lengthwise along the grid, then
// across it. A square one only has the one.
export const orientationsOf = (def: (typeof CONTAINER_DEFS)[number]) =>
  def.x === def.y
    ? [{ cx: def.x, cy: def.y, cz: def.z }]
    : [
        { cx: def.x, cy: def.y, cz: def.z },
        { cx: def.y, cy: def.x, cz: def.z },
      ];

// The first free spot for one container, lengthwise along the grid or across
// it, marked as taken in `occupied`. Lowest layer first, whichever way round.
export const placeInGrid = (
  def: (typeof CONTAINER_DEFS)[number],
  gridX: number,
  gridY: number,
  gridZ: number,
  occupied: Uint8Array,
): ContainerPlacement | undefined => {
  const orientations = orientationsOf(def).filter(
    ({ cx, cy, cz }) => cx <= gridX && cy <= gridY && cz <= gridZ,
  );

  for (let z = 0; z < gridZ; z++) {
    for (const { cx, cy, cz } of orientations) {
      if (z + cz > gridZ) continue;

      for (let y = 0; y <= gridY - cy; y++) {
        for (let x = 0; x <= gridX - cx; x++) {
          const spot = { x, y, z, cx, cy, cz };
          if (!spotFits(spot, gridX, gridY, gridZ, occupied)) continue;

          occupy(spot, gridX, gridY, occupied);

          return { size: def.size, ...spot };
        }
      }
    }
  }

  return undefined;
};

// A grid of whole SCU cells filled largest containers first, as a hold is
// loaded for the most cargo in the fewest crates.
export const packGrid = (
  gridX: number,
  gridY: number,
  gridZ: number,
  maxSize = 32,
): ContainerPlacement[] => {
  const placements: ContainerPlacement[] = [];
  if (gridX <= 0 || gridY <= 0 || gridZ <= 0) return placements;

  const occupied = new Uint8Array(gridX * gridY * gridZ);

  for (const def of CONTAINER_DEFS) {
    if (def.size > maxSize) continue;

    let placement = placeInGrid(def, gridX, gridY, gridZ, occupied);
    while (placement) {
      placements.push(placement);
      placement = placeInGrid(def, gridX, gridY, gridZ, occupied);
    }
  }

  return placements;
};
