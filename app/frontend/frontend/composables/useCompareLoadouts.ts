import { useQueries } from "@tanstack/vue-query";
import type { MaybeRefOrGetter } from "vue";
import {
  type LoadoutSlot,
  type ModelExtended,
  ModelProductionStatusEnum,
  type VehicleLoadout,
  VehicleLoadoutKindEnum,
  getLoadoutSlotsQueryOptions,
  getLoadoutsQueryOptions,
  getModelSystemLoadoutSlotsQueryOptions,
  getModelSystemLoadoutsQueryOptions,
} from "@/services/fyApi";
import { parseCompareShip } from "@/frontend/utils/compareShip";
import { useSessionStore } from "@/frontend/stores/session";

export type CompareLoadoutChoices = {
  own: VehicleLoadout[];
  system: VehicleLoadout[];
};

export type CompareLoadout = {
  loadout?: VehicleLoadout;
  slots?: LoadoutSlot[];
  loading: boolean;
  // Named by the link, and not one this reader can see.
  missing: boolean;
};

/**
 * The loadouts every compared ship can be shown with -- the reader's own and
 * the ones the game ships -- and the one each column asks for.
 */
export const useCompareLoadouts = (
  keys: MaybeRefOrGetter<string[]>,
  models: MaybeRefOrGetter<ModelExtended[]>,
) => {
  const sessionStore = useSessionStore();

  // Nothing can be fitted to a ship nobody flies yet.
  const ships = computed(() =>
    toValue(models).filter(
      (model) =>
        model.productionStatus === ModelProductionStatusEnum.FLIGHT_READY,
    ),
  );

  const system = useQueries({
    queries: computed(() =>
      ships.value.map((model) =>
        getModelSystemLoadoutsQueryOptions(model.slug),
      ),
    ),
  });

  const own = useQueries({
    queries: computed(() =>
      sessionStore.isAuthenticated
        ? ships.value.map((model) =>
            getLoadoutsQueryOptions({ modelId: model.id }),
          )
        : [],
    ),
  });

  const indexOf = (slug: string) =>
    ships.value.findIndex((model) => model.slug === slug);

  const choicesFor = (slug: string): CompareLoadoutChoices => {
    const index = indexOf(slug);

    return {
      // The parts of a build kept on another site are not known here.
      own: ((own.value[index]?.data ?? []) as VehicleLoadout[]).filter(
        (loadout) => loadout.kind === VehicleLoadoutKindEnum.FLEETYARDS,
      ),
      system: (system.value[index]?.data ?? []) as VehicleLoadout[],
    };
  };

  const choicesLoading = (slug: string) => {
    const index = indexOf(slug);

    return Boolean(
      system.value[index]?.isLoading || own.value[index]?.isLoading,
    );
  };

  const chosen = computed(() =>
    toValue(keys).flatMap((key) => {
      const { slug, loadoutId } = parseCompareShip(key);
      if (!loadoutId) return [];

      const { own: mine, system: provided } = choicesFor(slug);
      const loadout = [...mine, ...provided].find(
        (entry) => entry.id === loadoutId,
      );

      return [{ key, slug, loadout }];
    }),
  );

  const named = computed(() => chosen.value.filter((entry) => entry.loadout));

  const slots = useQueries({
    queries: computed(() =>
      named.value.map(({ slug, loadout }) =>
        loadout!.system
          ? getModelSystemLoadoutSlotsQueryOptions(slug, loadout!.id)
          : getLoadoutSlotsQueryOptions(loadout!.id),
      ),
    ),
  });

  const loadouts = computed(
    () =>
      new Map<string, CompareLoadout>(
        chosen.value.map(({ key, slug, loadout }) => {
          const known = toValue(models).some((model) => model.slug === slug);
          if (!loadout) {
            const loading = !known || choicesLoading(slug);

            return [key, { loading, missing: !loading }];
          }

          const query =
            slots.value[named.value.findIndex((entry) => entry.key === key)];

          return [
            key,
            {
              loadout,
              slots: query?.data as LoadoutSlot[] | undefined,
              loading: !query || query.isPending,
              missing: Boolean(query?.isError),
            },
          ];
        }),
      ),
  );

  return { choicesFor, loadouts };
};
