import type { CargoHold } from "@/services/fyApi";
import {
  SCU_UNIT,
  occupy,
  spotFits,
  type ContainerPlacement,
} from "@/shared/utils/CargoContainers";
import { containerDef, type ContainerRequest } from "./constants";

export type Spot = Omit<ContainerPlacement, "size">;

// Where a player stood one crate of a stock position, by hand.
export type PinnedPlacement = {
  positionId: string;
  hold: string;
  x: number;
  y: number;
  z: number;
  rotated: boolean;
  size: number;
};

export type HoldGridState = {
  key: string;
  gridX: number;
  gridY: number;
  gridZ: number;
  maxSize: number;
  occupied: Uint8Array;
};

const cellsOf = (hold: CargoHold) =>
  [hold.dimensions.x, hold.dimensions.y, hold.dimensions.z].map((metres) =>
    Math.floor(metres / SCU_UNIT),
  );

/**
 * A name for each hold that outlasts a change to the ship: where it is fitted,
 * its name and its size in cells, counted among the holds alike. A module
 * fitted or taken off leaves the other holds' names as they were, and a hold
 * that changes size is no longer the one its crates were stood in.
 */
export const holdKeys = (holds: CargoHold[]) => {
  const seen = new Map<string, number>();

  return holds.map((hold) => {
    const base = [hold.placedIn ?? "", hold.name ?? "", cellsOf(hold).join("x")]
      .join("|")
      .slice(0, 90);
    const nth = seen.get(base) ?? 0;
    seen.set(base, nth + 1);

    return `${base}|${nth}`;
  });
};

export const orientation = (
  def: { x: number; y: number; z: number },
  rotated: boolean,
) =>
  rotated && def.x !== def.y
    ? { cx: def.y, cy: def.x, cz: def.z }
    : { cx: def.x, cy: def.y, cz: def.z };

export const isRotated = (def: { x: number; y: number }, { cx }: Spot) =>
  def.x !== def.y && cx === def.y;

const poolKey = (positionId: string, size: number) => `${positionId}|${size}`;

export type PinnedSpot = {
  holdIndex: number;
  spot: Spot;
  request: ContainerRequest;
};

/**
 * Stands the crates a player placed where they put them, lowest first, as
 * long as the spot is still valid and the position is still drawn in a crate
 * of that size. What is left over is returned to be packed automatically.
 */
export const pinPlacements = (
  placements: PinnedPlacement[],
  requests: ContainerRequest[],
  grids: (HoldGridState | null)[],
) => {
  const pool = new Map<string, { request: ContainerRequest; left: number }>();

  for (const request of requests) {
    if (!request.positionId) continue;

    const key = poolKey(request.positionId, request.size);
    const entry = pool.get(key);
    if (entry) entry.left += request.quantity;
    else pool.set(key, { request, left: request.quantity });
  }

  const gridIndex = new Map(
    grids.flatMap((grid, index) => (grid ? [[grid.key, index]] : [])),
  );

  const pinned: PinnedSpot[] = [];
  const used = new Map<string, number>();

  for (const placement of [...placements].sort((a, b) => a.z - b.z)) {
    const key = poolKey(placement.positionId, placement.size);
    const entry = pool.get(key);
    if (!entry || entry.left <= 0) continue;

    const holdIndex = gridIndex.get(placement.hold);
    if (holdIndex === undefined) continue;

    const grid = grids[holdIndex]!;
    const def = containerDef(entry.request);
    if (!def || def.size > grid.maxSize) continue;

    const spot = {
      x: placement.x,
      y: placement.y,
      z: placement.z,
      ...orientation(def, placement.rotated),
    };
    if (!spotFits(spot, grid.gridX, grid.gridY, grid.gridZ, grid.occupied))
      continue;

    occupy(spot, grid.gridX, grid.gridY, grid.occupied);
    entry.left -= 1;
    used.set(key, (used.get(key) ?? 0) + 1);
    pinned.push({ holdIndex, spot, request: entry.request });
  }

  const remaining = requests.flatMap((request) => {
    if (!request.positionId) return [request];

    const key = poolKey(request.positionId, request.size);
    const taken = Math.min(request.quantity, used.get(key) ?? 0);
    used.set(key, (used.get(key) ?? 0) - taken);

    return request.quantity > taken
      ? [{ ...request, quantity: request.quantity - taken }]
      : [];
  });

  return { pinned, remaining };
};

// Whether a crate can be picked up: nothing stands on it.
export const liftable = (
  { x, y, z, cx, cy, cz }: Spot,
  { gridX, gridY, gridZ, occupied }: HoldGridState,
) => {
  const top = z + cz;
  if (top >= gridZ) return true;

  for (let dy = 0; dy < cy; dy++) {
    for (let dx = 0; dx < cx; dx++) {
      if (occupied[x + dx + (y + dy) * gridX + top * gridX * gridY])
        return false;
    }
  }

  return true;
};

/**
 * Where a crate lands when let go with its footprint about a point on the
 * hold's floor, in cells: on the floor or on top of what is there. `fits`
 * says whether it may stand there.
 */
export const landingSpot = (
  centre: { x: number; y: number },
  { cx, cy, cz }: { cx: number; cy: number; cz: number },
  { gridX, gridY, gridZ, occupied }: Omit<HoldGridState, "key" | "maxSize">,
): { spot: Spot; fits: boolean } => {
  const clamp = (value: number, max: number) =>
    Math.max(0, Math.min(Math.max(0, max), value));

  const x = clamp(Math.round(centre.x - cx / 2), gridX - cx);
  const y = clamp(Math.round(centre.y - cy / 2), gridY - cy);

  for (let z = 0; z + cz <= gridZ; z++) {
    const spot = { x, y, z, cx, cy, cz };
    if (spotFits(spot, gridX, gridY, gridZ, occupied))
      return { spot, fits: true };
  }

  let top = 0;
  for (let z = 0; z < gridZ; z++) {
    for (let dy = 0; dy < cy; dy++) {
      for (let dx = 0; dx < cx; dx++) {
        const inside = x + dx < gridX && y + dy < gridY;
        if (inside && occupied[x + dx + (y + dy) * gridX + z * gridX * gridY])
          top = z + 1;
      }
    }
  }

  return { spot: { x, y, z: top, cx, cy, cz }, fits: false };
};

export const sameSpot = (a?: Spot, b?: Spot) =>
  !!a && !!b && a.x === b.x && a.y === b.y && a.z === b.z && a.cx === b.cx;

/**
 * Whether a crate set down at a spot stands on the floor or wholly on crates
 * that keep their place too. A crate the view packs by itself moves as the
 * stock changes, and one stood on it would be left over a gap.
 */
export const restsOnPinned = (
  { x, y, z, cx, cy }: Spot,
  { gridX, gridY }: Pick<HoldGridState, "gridX" | "gridY">,
  pinned: Uint8Array,
) => {
  if (z === 0) return true;

  for (let dy = 0; dy < cy; dy++) {
    for (let dx = 0; dx < cx; dx++) {
      if (!pinned[x + dx + (y + dy) * gridX + (z - 1) * gridX * gridY])
        return false;
    }
  }

  return true;
};
