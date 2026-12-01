import { computed, toValue, type MaybeRefOrGetter } from "vue";
import {
  type FilterOption,
  FleetContractDestinationHolderEnum,
  useHangarContractDestinations,
} from "@/services/fyApi";
import type { DepositTarget } from "@/frontend/composables/useDepositTargets";

/**
 * The contracts a deposit into this inventory can be filed under: those the
 * reader works on that deliver into it. Goods gathered straight into a
 * contract's destination count towards it only when filed, because a transfer
 * cannot go into the inventory it leaves from.
 *
 * Matched by slug, which is what a deposit target carries. A hangar slug is
 * only unique per holder, so a personal destination has to be the reader's own
 * -- which is what `immediate` says.
 */
export const useContractDepositOptions = (
  target: MaybeRefOrGetter<DepositTarget | undefined>,
  enabled: MaybeRefOrGetter<boolean>,
) => {
  const { data: destinations } = useHangarContractDestinations({
    query: { enabled: computed(() => toValue(enabled)) },
  });

  return computed<FilterOption[]>(() => {
    const current = toValue(target);
    if (!current || current.kind === "vehicle" || !toValue(enabled)) return [];

    return (destinations.value ?? [])
      .filter(({ destination, fleetSlug, immediate }) => {
        if (destination.slug !== current.slug) return false;

        return current.kind === "fleet"
          ? destination.holder === FleetContractDestinationHolderEnum.FLEET &&
              fleetSlug === current.fleetSlug
          : destination.holder === FleetContractDestinationHolderEnum.USER &&
              immediate;
      })
      .map(({ contractId, contractTitle }) => ({
        value: contractId,
        label: contractTitle,
      }));
  });
};
