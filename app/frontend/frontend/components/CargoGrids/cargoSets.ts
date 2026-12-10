import {
  CONTAINER_DEFS,
  encodeContainerCounts,
  parseContainerCounts,
  type ContainerRequest,
} from "@/frontend/components/CargoGridViewer/constants";

export enum CargoSetModesEnum {
  // So many SCU, split into containers no larger than `size`.
  AMOUNT = "amount",
  // So many containers of exactly `size`.
  COUNT = "count",
}

export type CargoSet = {
  // The commodity's slug; any cargo at all without one.
  commodity?: string;
  mode: CargoSetModesEnum;
  quantity: number;
  size: number;
};

export type PackedSet = {
  size: number;
  parts: ContainerRequest[];
  scu: number;
  count: number;
  // What the smallest container on offer is too big for.
  leftOver: number;
};

// Largest first, as they are loaded.
export const CARGO_SIZES = CONTAINER_DEFS.map((def) => def.size);

// More than any ship's hold takes, and few enough for the viewer to draw.
export const MAX_QUANTITY = 9999;

const wholeQuantity = (quantity: unknown) => {
  const value = Math.floor(Number(quantity));

  return Number.isFinite(value)
    ? Math.min(Math.max(value, 0), MAX_QUANTITY)
    : 0;
};

// The fractions of an SCU some commodities also come in have no place on a
// cargo grid.
export const cargoSizes = (containerSizes?: number[]) => {
  const offered = CARGO_SIZES.filter((size) => containerSizes?.includes(size));

  return offered.length ? offered : CARGO_SIZES;
};

export const packSet = (
  set: CargoSet,
  sizes: number[] = CARGO_SIZES,
): PackedSet => {
  const usable = sizes.filter((size) => size <= set.size);
  const size = usable[0] ?? sizes[sizes.length - 1];
  const quantity = wholeQuantity(set.quantity);
  const parts: ContainerRequest[] = [];
  let leftOver = 0;

  if (set.mode === CargoSetModesEnum.COUNT) {
    if (quantity > 0) parts.push({ size, quantity });
  } else {
    leftOver = quantity;

    for (const candidate of usable.length ? usable : [size]) {
      const fitting = Math.floor(leftOver / candidate);
      if (!fitting) continue;

      parts.push({ size: candidate, quantity: fitting });
      leftOver -= fitting * candidate;
    }
  }

  return {
    size,
    parts,
    scu: parts.reduce((sum, part) => sum + part.size * part.quantity, 0),
    count: parts.reduce((sum, part) => sum + part.quantity, 0),
    leftOver,
  };
};

export const setsFromCounts = (counts: Record<number, number>): CargoSet[] =>
  CARGO_SIZES.filter((size) => counts[size] > 0).map((size) => ({
    mode: CargoSetModesEnum.COUNT,
    quantity: wholeQuantity(counts[size]),
    size,
  }));

const AMOUNT_PATTERN = /^(?:([a-z0-9-]+):)?(\d+)@(\d+)$/;
const COUNT_PATTERN = /^(?:([a-z0-9-]+):)?(\d+)x(\d+)$/;

const parseSet = (value: string): CargoSet | undefined => {
  const amount = AMOUNT_PATTERN.exec(value);
  const count = COUNT_PATTERN.exec(value);
  const match = amount ?? count;
  if (!match) return undefined;

  const quantity = wholeQuantity(match[2]);
  const size = Number(match[3]);
  if (!quantity || !CARGO_SIZES.includes(size)) return undefined;

  return {
    commodity: match[1],
    mode: amount ? CargoSetModesEnum.AMOUNT : CargoSetModesEnum.COUNT,
    quantity,
    size,
  };
};

// `cargo` carries whole sets; `containers` is the plain count per size that
// other pages link with.
export const parseCargoSets = (query: {
  cargo?: unknown;
  containers?: unknown;
}): CargoSet[] => {
  if (typeof query.cargo === "string") {
    return query.cargo
      .split(",")
      .map(parseSet)
      .filter((set): set is CargoSet => !!set);
  }

  return setsFromCounts(parseContainerCounts(query.containers));
};

const encodeSet = ({ commodity, mode, quantity, size }: CargoSet) => {
  const load =
    mode === CargoSetModesEnum.COUNT
      ? `${quantity}x${size}`
      : `${quantity}@${size}`;

  return commodity ? `${commodity}:${load}` : load;
};

export const encodeCargoSets = (sets: CargoSet[]): Record<string, string> => {
  if (!sets.length) return {};

  const sizes = new Set(sets.map(({ size }) => size));
  const plain = sets.every(
    ({ commodity, mode }) => !commodity && mode === CargoSetModesEnum.COUNT,
  );

  if (plain && sizes.size === sets.length) {
    return {
      containers: encodeContainerCounts(
        Object.fromEntries(sets.map(({ size, quantity }) => [size, quantity])),
      ),
    };
  }

  return { cargo: sets.map(encodeSet).join(",") };
};
