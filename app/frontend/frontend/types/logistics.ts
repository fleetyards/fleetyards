import type {
  FleetInventoryStockHolder,
  InventoryCraftedRef,
  InventoryStockPlacement,
  MediaFile,
} from "@/services/fyApi";
export type InventoryReference = {
  name?: string;
  slug?: string;
};

/**
 * The game item an entry points at. `available` is false once the current
 * build stops shipping it: the entry still resolves, but the pickers no
 * longer offer the item for new ones.
 */
export type InventoryItemReference = {
  id?: string;
  type?: string;
  name?: string;
  slug?: string;
  listed?: boolean;
  available?: boolean;
};

/**
 * Structural shape shared by the generated Fleet* and Hangar* inventory
 * models, so the logistics components can render either without knowing
 * which owner the inventory belongs to.
 */
export type InventoryStockRecord = {
  id: string;
  // The row's `lotKey`, unique where `id` is not: every lot of a position
  // carries the position's id. Set by the stock table to select by.
  lotId?: string;
  slug?: string;
  name: string;
  category: string;
  unit: string;
  quality?: number | null;
  qualityMin?: number | null;
  qualityMax?: number | null;
  netQuantity: number;
  // How much of a hold it fills, where anything has measured it.
  volumeScu?: number | null;
  inventory?: InventoryReference;
  // Present where every entry in the row names the same catalogue record.
  item?: {
    id?: string;
    type?: string;
    slug?: string | null;
    listed?: boolean;
  } | null;
  image?: MediaFile | null;
  // A crafted lot: the recipe and the grades it was made from.
  crafted?: InventoryCraftedRef;
  // Who carries the row, on a fleet inventory: largest share first, the
  // unassigned share (a null holder) last.
  holders?: FleetInventoryStockHolder[];
  // Where the player stood the position's crates in the 3D view.
  placements?: InventoryStockPlacement[];
};

export type InventoryVehicleReference = {
  id: string;
  name: string;
  serial?: string | null;
  model?: {
    name?: string;
    slug?: string;
    cargo?: number;
    personalInventory?: number;
    image?: { url?: string; mediumUrl?: string };
  };
};

export type InventoryPanelRecord = {
  id: string | null;
  name: string;
  slug?: string | null;
  personal?: boolean;
  location?: string | null;
  // The place the text names, where it is one of ours.
  linkedLocation?: { slug: string; name?: string | null } | null;
  entriesCount: number;
  totalScu?: number;
  totalUnits?: number;
  // Out on a transfer nobody has answered. Gone from the totals above, so
  // without this the goods simply vanish from the page that sent them.
  inTransitScu?: number;
  inTransitUnits?: number;
  totalVolumeScu?: number;
  // Only `url` is guaranteed. The serializer emits the sized variants just for
  // an attachment that is representable (or a vector, where all four are the
  // same file), so anything else arrives with the original and nothing else.
  image?: { url?: string; mediumUrl?: string; smallUrl?: string };
  // The preset somebody picked, as opposed to the one the name hashes to.
  imagePreset?: string | null;
  vehicle?: InventoryVehicleReference | null;
};

/**
 * Which inventory a logistics modal writes to, and through which endpoints. A
 * ship inventory has no slug worth addressing — two Ironclads share one — so it
 * is reached through the ship.
 */
export type InventoryTarget =
  | { kind: "hangar"; slug: string }
  | { kind: "vehicle"; vehicleId: string };

export type FleetInventoryTarget = {
  kind: "fleet";
  fleetSlug: string;
  slug: string;
};

export type InventoryLedgerRecord = {
  id: string;
  stockSlug?: string;
  name: string;
  category: string;
  unit: string;
  entryType: string;
  quality?: number;
  quantity: number;
  notes?: string;
  // Set when a transfer wrote this entry rather than a person.
  transferId?: string | null;
  // Structural, and no stricter than the generated shapes: the three entry
  // kinds each get their own `…ItemTransfer` type and all of them have to
  // satisfy this one record.
  transfer?: {
    id?: string;
    // From this entry's point of view: a deposit arrived, a withdrawal left.
    direction?: string;
    counterparty?: { kind: string; name: string; slug: string } | null;
    inventory?: { name?: string; kind?: string } | null;
  } | null;
  createdAt?: string | null;
  inventory?: InventoryReference;
  item?: InventoryItemReference | null;
  image?: MediaFile | null;
  // Present on a crafted part only.
  crafted?: InventoryCraftedRef;
};
