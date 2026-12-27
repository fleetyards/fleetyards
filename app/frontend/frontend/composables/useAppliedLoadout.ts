import type { MaybeRefOrGetter } from "vue";
import { shipUnderLoadout } from "@/frontend/composables/useCompareShips";
import { useLoadoutFitting } from "@/frontend/composables/useLoadoutFitting";
import type { SystemLoadout } from "@/frontend/composables/useSystemLoadouts";
import {
  type ModelExtended,
  useLoadoutSlots,
  useModelSystemLoadoutSlots,
} from "@/services/fyApi";

/**
 * A ship page's ship as one loadout leaves it: the fitting for its hardpoints,
 * and the model with the figures the loadout changes. Without a loadout, and
 * until one is in, the ship is the stock one.
 */
export const useAppliedLoadout = (
  model: MaybeRefOrGetter<ModelExtended>,
  loadout: MaybeRefOrGetter<SystemLoadout | undefined>,
) => {
  const ownId = () => {
    const wanted = toValue(loadout);

    return wanted && !wanted.system ? wanted.id : "";
  };

  const systemId = () => {
    const wanted = toValue(loadout);

    return wanted?.system ? wanted.id : "";
  };

  const own = useLoadoutSlots(ownId, { query: { enabled: () => !!ownId() } });

  const system = useModelSystemLoadoutSlots(
    () => toValue(model).slug,
    systemId,
    { query: { enabled: () => !!systemId() } },
  );

  const slotsQuery = computed(() => (systemId() ? system : own));

  // The query client keeps the last answer while the next one loads, and that
  // is another loadout's.
  const slots = computed(() =>
    toValue(loadout) && !slotsQuery.value.isPlaceholderData.value
      ? slotsQuery.value.data.value
      : undefined,
  );

  const {
    hardpoints,
    changed,
    crafted,
    changesFromStock,
    modelModules,
    tree,
    loading: fittingLoading,
  } = useLoadoutFitting({
    model,
    loadoutSlots: slots,
    items: () => toValue(loadout)?.items,
    enabled: () => !!toValue(loadout),
  });

  const settled = computed(
    () =>
      !!toValue(loadout) &&
      !fittingLoading.value &&
      !slotsQuery.value.isLoading.value &&
      !slotsQuery.value.isPlaceholderData.value,
  );

  const ready = computed(
    () => settled.value && !!slots.value && !!hardpoints.value,
  );

  const ship = computed(() => {
    const applied = toValue(loadout);

    return ready.value && applied
      ? shipUnderLoadout(
          toValue(model),
          applied,
          tree.value,
          modelModules.value,
        )
      : toValue(model);
  });

  return {
    ship,
    slots: computed(() => (ready.value ? slots.value : undefined)),
    fitting: computed(() => (ready.value ? hardpoints.value : undefined)),
    changed,
    crafted,
    changesFromStock: computed(() =>
      ready.value ? changesFromStock.value : [],
    ),
    ready,
    loading: computed(() => !!toValue(loadout) && !settled.value),
    failed: computed(() => settled.value && !ready.value),
  };
};
