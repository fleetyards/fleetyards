import type { MaybeRefOrGetter } from "vue";
import {
  ModelProductionStatusEnum,
  type Vehicle,
  type VehicleLoadout,
  type VehicleLoadoutMinimal,
  useModelSystemLoadouts,
} from "@/services/fyApi";
import type { LoadoutModel } from "@/frontend/composables/useLoadoutTarget";

export type SystemLoadout = VehicleLoadout | VehicleLoadoutMinimal;

/**
 * The fittings the game ships on a model, the same for everybody. Read for a
 * ship in the hangar, each says whether that ship flies it, and one it flies
 * stays in the list after the game dropped it.
 */
export const useSystemLoadouts = (
  model: MaybeRefOrGetter<LoadoutModel | undefined>,
  vehicle: MaybeRefOrGetter<Vehicle | undefined> = undefined,
) => {
  const { data, isLoading } = useModelSystemLoadouts(
    () => toValue(model)?.slug ?? "",
    {
      query: {
        enabled: () =>
          toValue(model)?.productionStatus ===
          ModelProductionStatusEnum.FLIGHT_READY,
      },
    },
  );

  const systemLoadouts = computed<SystemLoadout[]>(() => {
    const offered: SystemLoadout[] = data.value ?? [];
    const flown = toValue(vehicle)?.activeLoadout;

    const dropped =
      flown?.system && !offered.some((loadout) => loadout.id === flown.id)
        ? [flown]
        : [];

    return [...offered, ...dropped].map((loadout) => ({
      ...loadout,
      active: loadout.id === flown?.id,
    }));
  });

  return { systemLoadouts, isLoading };
};
