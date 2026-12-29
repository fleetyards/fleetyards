import {
  type EffectScope,
  type MaybeRefOrGetter,
  effectScope,
  getCurrentInstance,
  shallowReactive,
} from "vue";
import {
  type CompareLoadout,
  useCompareLoadouts,
} from "@/frontend/composables/useCompareLoadouts";
import { useCompareHardpoints } from "@/frontend/composables/useCompareHardpoints";
import type { FittedSlot } from "@/frontend/composables/useComponentFitting";
import { useLoadoutFitting } from "@/frontend/composables/useLoadoutFitting";
import type { CompareShip } from "@/frontend/components/Compare/types";
import { medicalBedsAfterSwap } from "@/frontend/utils/medicalBeds";
import { parseCompareShip } from "@/frontend/utils/compareShip";
import {
  type ComponentController,
  type Hardpoint,
  HardpointCategoryEnum,
  type ModelExtended,
  type ModelModule,
  type VehicleLoadout,
  VehicleLoadoutItemTypeEnum,
} from "@/services/fyApi";

type Fitting = ReturnType<typeof useLoadoutFitting>;

// Speeds come from the flight blade, and only a swapped one changes them.
const speedsOf = (
  speeds: ModelExtended["speeds"],
  tree: FittedSlot[],
): ModelExtended["speeds"] => {
  const entry = tree.find(
    ({ slot }) => slot.category === HardpointCategoryEnum.CONTROLLER,
  );
  const blade = entry?.content?.typeData as ComponentController | undefined;
  if (!blade || entry?.content?.id === entry?.slot.stock?.id) return speeds;

  return {
    ...speeds,
    scmSpeed: blade.scmSpeed ?? speeds.scmSpeed,
    scmSpeedBoosted: blade.scmSpeedBoosted ?? speeds.scmSpeedBoosted,
    reverseSpeedBoosted:
      blade.reverseSpeedBoosted ?? speeds.reverseSpeedBoosted,
    maxSpeed: blade.maxSpeed ?? speeds.maxSpeed,
    pitch: blade.angularVelocity?.pitch ?? speeds.pitch,
    yaw: blade.angularVelocity?.yaw ?? speeds.yaw,
    roll: blade.angularVelocity?.roll ?? speeds.roll,
  };
};

/**
 * The ship as a loadout leaves it, for the figures that are the ship's own: its
 * speeds under another flight blade, what the fitted modules carry on top of the
 * hull's hold, and the medical beds they bring or take away.
 */
export const shipUnderLoadout = (
  model: ModelExtended,
  loadout: Pick<VehicleLoadout, "items">,
  tree: FittedSlot[],
  modules: ModelModule[],
): ModelExtended => {
  const fitted = loadout.items
    .filter((item) => item.itemType === VehicleLoadoutItemTypeEnum.MODEL_MODULE)
    .flatMap((item) => modules.find((mod) => mod.id === item.itemId) ?? []);

  const cargo = fitted.reduce(
    (total, mod) => total + (mod.metrics?.cargo || 0),
    model.metrics.cargo || 0,
  );

  // A slot the loadout does not name keeps the module it is delivered with.
  const replaced = modules.filter(
    (mod) =>
      mod.stock && loadout.items.some((item) => item.slotPath === mod.slot),
  );

  const medicalBeds = medicalBedsAfterSwap(
    model.metrics.medicalBeds,
    replaced.map((mod) => mod.metrics?.medicalBeds),
    fitted.map((mod) => mod.metrics?.medicalBeds),
  );

  return {
    ...model,
    speeds: speedsOf(model.speeds, tree),
    metrics: {
      ...model.metrics,
      cargo,
      maxCargo: cargo,
      medicalBeds,
      // The loadout has settled which modules are fitted.
      moduleMedicalBeds: undefined,
    },
    cargoHolds: [
      ...(model.cargoHolds ?? []),
      ...fitted.flatMap((mod) => mod.cargoHolds ?? []),
    ],
  };
};

/**
 * The columns of a ship comparison and the parts each is measured from: the
 * stock ship's, or those of the loadout its key names. A loadout the reader
 * cannot see leaves the ship as it comes.
 */
export const useCompareShips = (
  keys: MaybeRefOrGetter<string[]>,
  models: MaybeRefOrGetter<ModelExtended[]>,
) => {
  const { hardpointsFor: stockHardpoints, loading: stockLoading } =
    useCompareHardpoints(models);

  const { choicesFor, loadouts } = useCompareLoadouts(keys, models);

  const modelOf = (key: string) => {
    const { slug } = parseCompareShip(key);

    return toValue(models).find((model) => model.slug === slug);
  };

  const app = getCurrentInstance()!.appContext.app;
  const scopes = new Map<string, EffectScope>();
  const fittings = shallowReactive(new Map<string, Fitting>());

  const wantedOf = (key: string): CompareLoadout | undefined => {
    const wanted = loadouts.value.get(key);

    return wanted?.slots ? wanted : undefined;
  };

  // A fitting follows its column: one is set up when a column asks for a
  // loadout and torn down with it, so the others keep what they have loaded.
  watch(
    () => [...loadouts.value.keys()],
    (current) => {
      [...scopes.keys()]
        .filter((key) => !current.includes(key))
        .forEach((key) => {
          scopes.get(key)?.stop();
          scopes.delete(key);
          fittings.delete(key);
        });

      current
        .filter((key) => !scopes.has(key))
        .forEach((key) => {
          const scope = effectScope(true);
          scopes.set(key, scope);

          const fitting = scope.run(() =>
            app.runWithContext(() =>
              useLoadoutFitting({
                model: () => (wantedOf(key) ? modelOf(key) : undefined),
                loadoutSlots: () => wantedOf(key)?.slots,
                items: () => wantedOf(key)?.loadout?.items,
              }),
            ),
          );
          if (fitting) fittings.set(key, fitting);
        });
    },
    { immediate: true },
  );

  onScopeDispose(() => scopes.forEach((scope) => scope.stop()));

  const isLoading = (key: string) => {
    const wanted = loadouts.value.get(key);
    if (!wanted || wanted.missing) return false;

    return wanted.loading || !!fittings.get(key)?.loading.value;
  };

  const loadoutOf = (key: string) => {
    const wanted = loadouts.value.get(key);

    return wanted?.missing ? undefined : wanted?.loadout;
  };

  const ships = computed<CompareShip[]>(() =>
    // In the models' order, which is by name; the columns of one ship keep the
    // order they were added in.
    toValue(models).flatMap((model) =>
      toValue(keys)
        .filter((key) => parseCompareShip(key).slug === model.slug)
        .map((key) => {
          const loadout = loadoutOf(key);
          const fitting = fittings.get(key);

          return {
            ...(loadout && fitting && !isLoading(key)
              ? shipUnderLoadout(
                  model,
                  loadout,
                  fitting.tree.value,
                  fitting.modelModules.value,
                )
              : model),
            key,
          };
        }),
    ),
  );

  const hardpointsFor = (ship: CompareShip): Hardpoint[] => {
    // Blank until it is known: the stock parts would read as the loadout's.
    if (isLoading(ship.key)) return [];

    return (
      (loadoutOf(ship.key) && fittings.get(ship.key)?.hardpoints.value) ||
      stockHardpoints(ship)
    );
  };

  const loading = computed(
    () => stockLoading.value || toValue(keys).some(isLoading),
  );

  // The ships whose link names a loadout this reader cannot see.
  const missing = computed(() =>
    ships.value.filter((ship) => loadouts.value.get(ship.key)?.missing),
  );

  return { ships, hardpointsFor, loadoutOf, choicesFor, missing, loading };
};
