import { ref } from "vue";
import { beforeEach, describe, expect, it, vi } from "vitest";
import type { DepositTarget } from "@/frontend/composables/useDepositTargets";

const destinations = ref<Record<string, unknown>[] | undefined>();

vi.mock(
  "@/services/fyApi/services/hangar-inventory-transfers/hangar-inventory-transfers",
  () => ({
    useHangarContractDestinations: () => ({ data: destinations }),
  }),
);

const { useContractDepositOptions } =
  await import("./useContractDepositOptions");

const destination = (overrides: Record<string, unknown>) => ({
  contractId: "c-1",
  contractTitle: "Buy titanium",
  contractSlug: "buy-titanium",
  fleetSlug: "crew",
  fleetName: "Crew",
  immediate: true,
  ...overrides,
});

const contractIds = (target: DepositTarget, enabled = true) =>
  useContractDepositOptions(
    () => target,
    () => enabled,
  ).value.map((option) => option.value);

describe("useContractDepositOptions", () => {
  beforeEach(() => {
    destinations.value = [
      destination({
        contractId: "own",
        destination: {
          id: "a",
          slug: "locker",
          name: "Locker",
          holder: "user",
        },
      }),
      destination({
        contractId: "authors",
        immediate: false,
        destination: {
          id: "b",
          slug: "locker",
          name: "Locker",
          holder: "user",
        },
      }),
      destination({
        contractId: "depot",
        immediate: false,
        destination: { id: "c", slug: "depot", name: "Depot", holder: "fleet" },
      }),
    ];
  });

  // Another author's inventory can share the reader's slug; only the one the
  // API says the reader holds is theirs.
  it("offers a personal destination only when it is the reader's own", () => {
    expect(contractIds({ kind: "hangar", slug: "locker" })).toEqual(["own"]);
  });

  it("offers a fleet destination of the same fleet", () => {
    expect(
      contractIds({ kind: "fleet", fleetSlug: "crew", slug: "depot" }),
    ).toEqual(["depot"]);
    expect(
      contractIds({ kind: "fleet", fleetSlug: "other", slug: "depot" }),
    ).toEqual([]);
  });

  it("offers nothing for a ship's hold or a withdrawal", () => {
    expect(contractIds({ kind: "vehicle", vehicleId: "v-1" })).toEqual([]);
    expect(contractIds({ kind: "hangar", slug: "locker" }, false)).toEqual([]);
  });
});
