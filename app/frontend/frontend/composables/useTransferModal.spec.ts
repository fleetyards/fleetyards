import { describe, expect, it, vi } from "vitest";
import type { InventoryStockRecord } from "@/frontend/types/logistics";

const emit = vi.fn();

vi.mock("@/shared/composables/useComlink", () => ({
  useComlink: () => ({ emit }),
}));

vi.mock("@/services/fyApi", () => ({
  useCreateFleetInventoryTransfer: () => ({ mutateAsync: vi.fn() }),
  useCreateHangarInventoryTransfer: () => ({ mutateAsync: vi.fn() }),
}));

vi.mock("@/frontend/composables/useTransferTargets", () => ({
  useTransferTargets: () => ({
    targets: { value: [] },
    memberFleets: { value: [] },
    friendOptions: { value: [] },
  }),
}));

const { useTransferModal } = await import("./useTransferModal");
const { lotKey } = await import("./useStockLots");

const gold = (quality: number): InventoryStockRecord => ({
  id: "pos-gold",
  name: "Gold",
  category: "commodity",
  unit: "scu",
  quality,
  netQuantity: 1,
});

describe("useTransferModal", () => {
  it("opens a selection with the ticked lots only", () => {
    const records = [gold(120), gold(786)];
    const { openTransferForSelection } = useTransferModal({
      source: { id: "inventory-1", name: "Locker" },
      records,
      onSent: async () => undefined,
    });

    openTransferForSelection([lotKey(records[1])]);

    expect(emit).toHaveBeenCalledWith(
      "open-modal",
      expect.objectContaining({
        props: expect.objectContaining({ positions: [records[1]] }),
      }),
    );
  });
});
