import type { MaybeRefOrGetter } from "vue";
import { useQueryClient } from "@tanstack/vue-query";
import {
  type Model,
  type ModelExtended,
  type Vehicle,
  type VehicleLoadout,
  type VehicleLoadoutInput,
  activateVehicleLoadout,
  createLoadout,
  createVehicleLoadout,
  getLoadoutsQueryKey,
  getVehicleLoadoutsQueryKey,
  updateLoadout,
  updateVehicleLoadout,
  useLoadoutSlots,
  useLoadouts,
  useVehicleLoadoutSlots,
  useVehicleLoadouts,
} from "@/services/fyApi";
import { useSessionStore } from "@/frontend/stores/session";
import { useVehicleMutations } from "@/frontend/composables/useVehicleMutations";

export type LoadoutModel = Model | ModelExtended;

/**
 * Where the editor's loadouts live: the owner's loadouts for the model of a
 * ship in their hangar, which the ship can fly, or the reader's loadouts for a
 * model on its own, with no ship behind them. A reader who is not signed in
 * fits a model without anywhere to save it.
 */
export const useLoadoutTarget = (
  vehicle: MaybeRefOrGetter<Vehicle | undefined>,
  shipModel: MaybeRefOrGetter<LoadoutModel | undefined>,
  enabled: MaybeRefOrGetter<boolean>,
) => {
  const sessionStore = useSessionStore();
  const queryClient = useQueryClient();
  const { invalidateHangarQueries, invalidateVehiclePage } =
    useVehicleMutations();

  const ship = computed(() => toValue(vehicle));

  const model = computed<LoadoutModel | undefined>(
    () => ship.value?.model ?? toValue(shipModel),
  );

  const onShip = computed(() => !!ship.value);

  const canSave = computed(
    () => onShip.value || (!!model.value && sessionStore.isAuthenticated),
  );

  const formId = computed(() =>
    ship.value
      ? `vehicle-loadout-${ship.value.id}`
      : `model-loadout-${model.value?.slug ?? ""}`,
  );

  const listParams = computed(() => ({ modelId: model.value?.id }));

  const vehicleList = useVehicleLoadouts(() => ship.value?.id ?? "", {
    query: { enabled: () => toValue(enabled) && onShip.value },
  });

  const modelList = useLoadouts(listParams, {
    query: {
      enabled: () =>
        toValue(enabled) && !onShip.value && canSave.value && !!model.value,
    },
  });

  const loadouts = computed<VehicleLoadout[] | undefined>(() =>
    onShip.value ? vehicleList.data.value : modelList.data.value,
  );

  const loadoutsPending = computed(() => {
    if (onShip.value) return vehicleList.isPending.value;

    return canSave.value && modelList.isPending.value;
  });

  const listQueryKey = () =>
    ship.value
      ? getVehicleLoadoutsQueryKey(ship.value.id)
      : getLoadoutsQueryKey(listParams);

  const savedSlots = (loadoutId: MaybeRefOrGetter<string | undefined>) => {
    const onVehicle = useVehicleLoadoutSlots(
      () => ship.value?.id ?? "",
      () => toValue(loadoutId) ?? "",
      { query: { enabled: () => onShip.value && !!toValue(loadoutId) } },
    );
    const onModel = useLoadoutSlots(() => toValue(loadoutId) ?? "", {
      query: { enabled: () => !onShip.value && !!toValue(loadoutId) },
    });

    return computed(() =>
      onShip.value ? onVehicle.data.value : onModel.data.value,
    );
  };

  const create = (input: VehicleLoadoutInput) => {
    if (ship.value) return createVehicleLoadout(ship.value.id, input);

    return createLoadout({ ...input, modelId: model.value?.id ?? "" });
  };

  const update = (id: string, input: VehicleLoadoutInput) =>
    ship.value
      ? updateVehicleLoadout(ship.value.id, id, input)
      : updateLoadout(id, input);

  // A loadout alone is no ship's to fly.
  const activate = async (id: string) => {
    if (ship.value) await activateVehicleLoadout(ship.value.id, id);
  };

  const updateCachedLoadouts = (
    change: (loadout: VehicleLoadout) => VehicleLoadout,
  ) =>
    queryClient.setQueryData<VehicleLoadout[]>(listQueryKey(), (list) =>
      list?.map(change),
    );

  // A loadout is the player's for the model, whichever page saved it: the
  // ship page lists it, and any of their ships of that model may fly it.
  const invalidate = async ({ hangar = false } = {}) => {
    await Promise.all([
      ...(ship.value ? [invalidateVehiclePage(ship.value)] : []),
      ...(hangar || !ship.value ? [invalidateHangarQueries()] : []),
      queryClient.invalidateQueries({ queryKey: getLoadoutsQueryKey() }),
      // Every ship's loadout list, and from the ship page every ship's page:
      // none of them says which loadout it flies until it is fetched again.
      queryClient.invalidateQueries({
        predicate: ({ queryKey }) =>
          queryKey[0] === "vehicles" &&
          (queryKey[2] === "loadouts" ||
            (!ship.value && queryKey.length === 2)),
      }),
    ]);
  };

  return {
    model,
    onShip,
    canSave,
    formId,
    loadouts,
    loadoutsPending,
    activeLoadout: computed(() => ship.value?.activeLoadout),
    ownedModuleIds: computed(() => ship.value?.modelModuleIds ?? []),
    savedSlots,
    create,
    update,
    activate,
    updateCachedLoadouts,
    invalidate,
  };
};
