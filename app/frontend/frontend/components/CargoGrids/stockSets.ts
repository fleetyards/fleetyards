import {
  CARGO_SIZES,
  CargoItemKindsEnum,
  CargoSetModesEnum,
  cargoItemKey,
  type CargoItem,
  type CargoSet,
} from "./cargoSets";

// A row of a ship's stock, as far as loading it goes.
export type CargoStock = {
  category: string;
  unit: string;
  netQuantity: number;
  volumeScu?: number | null;
  item?: { type?: string; slug?: string | null } | null;
};

const itemKind = ({
  category,
  netQuantity,
  volumeScu,
  item,
}: CargoStock): CargoItemKindsEnum | undefined => {
  if (!item?.slug || !volumeScu || netQuantity < 1) return undefined;
  if (item.type === "Component") return CargoItemKindsEnum.COMPONENT;

  if (
    item.type === "Equipment" &&
    category === "container" &&
    CARGO_SIZES.includes(volumeScu / netQuantity)
  ) {
    return CargoItemKindsEnum.EQUIPMENT;
  }

  return undefined;
};

// The row as a thing that stands on the grid as itself, where it is one.
export const stockItem = (row: CargoStock): CargoItem | undefined => {
  const kind = itemKind(row);
  const slug = row.item?.slug;

  return kind && slug ? { kind, slug } : undefined;
};

// What a ship carries as a load: components and storage containers as
// themselves, each commodity in its own containers and everything else by its
// volume.
export const setsFromStock = (
  stock: CargoStock[],
  maxSize = CARGO_SIZES[0],
): CargoSet[] => {
  const size =
    CARGO_SIZES.find((candidate) => candidate <= maxSize) ?? CARGO_SIZES[0];
  const things = new Map<string, CargoSet>();
  const commodities = new Map<string, number>();
  let loose = 0;

  for (const row of stock) {
    const slug = row.item?.slug;
    const item = stockItem(row);

    if (item) {
      const key = cargoItemKey(item);
      const quantity = Math.floor(row.netQuantity);
      things.set(key, {
        item,
        mode: CargoSetModesEnum.COUNT,
        quantity: (things.get(key)?.quantity ?? 0) + quantity,
        size: 0,
      });
    } else if (row.item?.type === "Commodity" && slug && row.unit === "scu") {
      commodities.set(slug, (commodities.get(slug) ?? 0) + row.netQuantity);
    } else {
      loose += row.volumeScu ?? 0;
    }
  }

  const amounts: CargoSet[] = [];
  const amount = (quantity: number, commodity?: string) => {
    const whole = Math.floor(quantity);
    if (whole < 1) return;

    amounts.push({
      commodity,
      mode: CargoSetModesEnum.AMOUNT,
      quantity: whole,
      size,
    });
  };

  for (const [commodity, quantity] of commodities) {
    amount(quantity, commodity);
    loose += quantity % 1;
  }
  amount(loose);

  return [...things.values(), ...amounts];
};
