import {
  CARGO_SIZES,
  cargoItemKey,
  type CargoItem,
} from "@/frontend/components/CargoGrids/cargoSets";
import { stockItem } from "@/frontend/components/CargoGrids/stockSets";
import {
  containerDef,
  goodsColor,
  type ContainerRequest,
  type GridItem,
} from "@/frontend/components/CargoGridViewer/constants";
import type { InventoryStockRecord } from "@/frontend/types/logistics";
import type { CargoHold } from "@/services/fyApi";
import {
  CONTAINER_DEFS,
  SCU_UNIT,
  placeInGrid,
} from "@/shared/utils/CargoContainers";

export type StowedGoods = {
  label: string;
  commodity?: string;
  // In whole SCU, as nothing smaller has a place on a grid.
  scu: number;
  // What stands on the grid as itself, and how many of it.
  item?: GridItem;
  count?: number;
  // The stock position the goods are, where they are one position only:
  // only then can a crate of them be stood somewhere by hand.
  positionId?: string;
};

type GridItemOf = (item: CargoItem) => GridItem | null | undefined;

// The catalogue things among the records that could stand on the grid as
// themselves, to be looked up before the goods are stowed.
export const stockItems = (records: InventoryStockRecord[]) =>
  records.flatMap((record) => {
    const item = stockItem(record);

    return item ? [item] : [];
  });

// More than this is not worth a browser's while to draw.
export const MAX_CONTAINERS = 1000;

/**
 * What an inventory holds, by what it is hauled as: each commodity on its own,
 * a component or storage container the grid has a model for as itself, all
 * other gear together. `unmeasured` counts the rows nothing knows the size of.
 */
export const stowedGoods = (
  records: InventoryStockRecord[],
  gearLabel: string,
  gridItemOf: GridItemOf = () => undefined,
) => {
  const groups = new Map<string, StowedGoods>();
  const positions = new Map<StowedGoods, Set<string>>();
  let unmeasured = 0;

  const add = (group: StowedGoods, id: string) => {
    const ids = positions.get(group) ?? new Set();
    ids.add(id);
    positions.set(group, ids);
  };

  for (const record of records) {
    const { name, category, item, volumeScu, netQuantity } = record;

    if (volumeScu == null) {
      unmeasured += 1;
      continue;
    }

    const thing = stockItem(record);
    const gridItem = thing && gridItemOf(thing);

    if (thing && gridItem) {
      const key = `item:${cargoItemKey(thing)}`;
      const group = groups.get(key) ?? {
        label: gridItem.name,
        item: gridItem,
        count: 0,
        scu: 0,
      };
      // By the cells it stands on, which is what it takes up in the picture
      // and in a hold, whatever volume the game files under it.
      const { x, y, z } = gridItem.cells;
      const count = Math.floor(netQuantity);
      group.count = (group.count ?? 0) + count;
      group.scu += x * y * z * count;
      groups.set(key, group);
      add(group, record.id);
      continue;
    }

    const commodity =
      item?.type === "Commodity" ? (item.slug ?? undefined) : undefined;
    const bulk = !!commodity || category === "commodity";
    const key = bulk ? (commodity ?? `name:${name}`) : "gear:";

    const group = groups.get(key) ?? {
      label: bulk ? name : gearLabel,
      commodity,
      scu: 0,
    };
    group.scu += volumeScu;
    groups.set(key, group);
    if (bulk) add(group, record.id);
  }

  const goods = [...groups.values()]
    // Rounded first: three lots of 0.1 must not come to a hair over 0.3.
    .map((group) => {
      const ids = [...(positions.get(group) ?? [])];

      return {
        ...group,
        scu: Math.ceil(Number(group.scu.toFixed(4))),
        ...(ids.length === 1 ? { positionId: ids[0] } : {}),
      };
    })
    .filter(({ scu }) => scu > 0)
    .sort((a, b) => b.scu - a.scu);

  return { goods, unmeasured };
};

type SizesOf = (commodity?: string) => number[];

// What marks a stack in the viewer, and the goods in the list below it.
export const stackLabel = (index: number) => String(index + 1);

// The fewest containers the goods come in, none larger than `largest`. What
// they are not sold in small enough containers for travels in any other.
export const containersFor = (
  goods: StowedGoods[],
  sizesOf: SizesOf,
  largest: number,
): ContainerRequest[] =>
  goods.flatMap(
    (
      { commodity, scu, item, count, positionId },
      index,
    ): ContainerRequest[] => {
      if (item) {
        const { x, y, z } = item.cells;

        return count
          ? [
              {
                size: x * y * z,
                quantity: count,
                item,
                color: goodsColor(index),
                label: stackLabel(index),
                positionId,
              },
            ]
          : [];
      }

      let remaining = scu;

      return [...sizesOf(commodity), ...CARGO_SIZES]
        .filter((size) => size <= largest)
        .flatMap((size) => {
          const quantity = Math.floor(remaining / size);
          remaining -= quantity * size;

          return quantity
            ? [
                {
                  size,
                  quantity,
                  commodity,
                  color: goodsColor(index),
                  label: stackLabel(index),
                  positionId,
                },
              ]
            : [];
        });
    },
  );

const scuOf = (requests: ContainerRequest[]) =>
  requests.reduce((sum, { size, quantity }) => sum + size * quantity, 0);

const largestIn = (hold: CargoHold) => hold.maxContainerSize?.size || 32;

// How much of a load the holds take, packed the way the viewer packs them.
const stowedScu = (requests: ContainerRequest[], holds: CargoHold[]) => {
  const grids = [...holds]
    .sort((a, b) => a.capacity - b.capacity)
    .map((hold) => {
      const x = Math.floor(hold.dimensions.x / SCU_UNIT);
      const y = Math.floor(hold.dimensions.y / SCU_UNIT);
      const z = Math.floor(hold.dimensions.z / SCU_UNIT);

      return { hold, x, y, z, occupied: new Uint8Array(x * y * z) };
    });

  let stowed = 0;

  for (const request of [...requests].sort((a, b) => b.size - a.size)) {
    const def = containerDef(request);
    if (!def) continue;

    for (let nth = 0; nth < request.quantity; nth++) {
      const fits = grids.some(
        ({ hold, x, y, z, occupied }) =>
          def.size <= largestIn(hold) && placeInGrid(def, x, y, z, occupied),
      );
      // Holds only ever fill up.
      if (!fits) break;

      stowed += def.size;
    }
  }

  return stowed;
};

/**
 * The containers the goods are drawn in. In a ship, the largest ones that get
 * all of it into the hold: the biggest crates would leave corners empty and
 * say that a load does not fit which the ship is carrying.
 */
export const inventoryLoad = (
  goods: StowedGoods[],
  sizesOf: SizesOf,
  holds: CargoHold[],
): ContainerRequest[] => {
  if (!holds.length) return containersFor(goods, sizesOf, CARGO_SIZES[0]);

  const largest = Math.max(...holds.map(largestIn));
  const capacity = holds.reduce((sum, hold) => sum + hold.capacity, 0);
  const total = goods.reduce((sum, { scu }) => sum + scu, 0);

  let best = containersFor(goods, sizesOf, largest);
  if (total > capacity) return best;

  let most = stowedScu(best, holds);

  for (const size of CARGO_SIZES.filter((size) => size < largest)) {
    if (most === total) break;

    const requests = containersFor(goods, sizesOf, size);
    const stowed = stowedScu(requests, holds);
    if (stowed > most) {
      best = requests;
      most = stowed;
    }
  }

  return best;
};

// Cut down evenly, so that everything there is stays in the picture.
export const drawable = (requests: ContainerRequest[]) => {
  const count = requests.reduce((sum, { quantity }) => sum + quantity, 0);
  const share = Math.min(1, MAX_CONTAINERS / count);

  const drawn =
    share < 1
      ? requests.map((request) => ({
          ...request,
          quantity: Math.max(1, Math.floor(request.quantity * share)),
        }))
      : requests;

  return { requests: drawn, drawnScu: scuOf(drawn), totalScu: scuOf(requests) };
};

type Room = { x: number; y: number; z: number };

// A hair of slack, as 8.75 / 1.25 in floats can come to a shade under 7.
const cellsAlong = (metres: number) => Math.floor(metres / SCU_UNIT + 1e-9);

/**
 * A room somebody measured, as a hold the viewer packs the way it packs a
 * ship's: length and width on the floor, height up, whole SCU cells only.
 * Undefined when not even one SCU fits in it.
 */
export const roomHold = (room?: Room | null): CargoHold | undefined => {
  if (!room) return undefined;

  const [x, y, z] = [room.x, room.y, room.z].map(cellsAlong);
  const capacity = x * y * z;
  if (!capacity) return undefined;

  // Crates turn on the floor, never onto their side.
  const largest = CONTAINER_DEFS.find(
    (def) =>
      def.z <= z && ((def.x <= x && def.y <= y) || (def.y <= x && def.x <= y)),
  )!;
  const cellDimensions = (cx: number, cy: number, cz: number) => ({
    x: cx * SCU_UNIT,
    y: cy * SCU_UNIT,
    z: cz * SCU_UNIT,
  });

  return {
    name: null,
    dimensions: room,
    capacity,
    maxContainerSize: {
      size: largest.size,
      dimensions: cellDimensions(largest.x, largest.y, largest.z),
    },
    limits: {
      min: { capacity: 1, dimensions: cellDimensions(1, 1, 1) },
      max: {
        capacity: largest.size,
        dimensions: cellDimensions(largest.x, largest.y, largest.z),
      },
    },
  };
};

// How much of what it says it holds the goods take, and by how much they go
// over it.
export const capacityUse = (goods: StowedGoods[], capacityScu: number) => {
  const used = goods.reduce((sum, { scu }) => sum + scu, 0);

  return {
    used,
    share: Math.min(1, used / capacityScu),
    over: Math.max(0, used - capacityScu),
  };
};
