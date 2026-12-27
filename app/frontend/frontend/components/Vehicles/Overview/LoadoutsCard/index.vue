<script lang="ts">
export default {
  name: "VehicleOverviewLoadoutsCard",
};
</script>

<script lang="ts" setup>
import MetricsCard from "@/frontend/components/Models/MetricsCard/index.vue";
import AddonOption from "@/frontend/components/Models/AddonOption/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import { PillVariantsEnum } from "@/shared/components/base/Pill/types";
import { useI18n } from "@/shared/composables/useI18n";
import {
  type Vehicle,
  getVehicleLoadoutsQueryKey,
  useActivateVehicleLoadout,
  useDeactivateVehicleLoadout,
  useVehicleLoadouts,
} from "@/services/fyApi";
import { useQueryClient } from "@tanstack/vue-query";
import {
  type SystemLoadout,
  useSystemLoadouts,
} from "@/frontend/composables/useSystemLoadouts";
import { useVehicleRoute } from "@/frontend/composables/useVehicleRoute";
import { useVehicleModals } from "@/frontend/composables/useVehicleModals";
import { useVehicleMutations } from "@/frontend/composables/useVehicleMutations";

type Props = {
  vehicle: Vehicle;
};

const props = defineProps<Props>();

const { t } = useI18n();

const { data: loadouts, isLoading } = useVehicleLoadouts(
  () => props.vehicle.id,
);

const { systemLoadouts } = useSystemLoadouts(
  () => props.vehicle.model,
  () => props.vehicle,
);

const all = computed<SystemLoadout[]>(() => [
  ...(loadouts.value || []),
  ...systemLoadouts.value,
]);

const name = (loadout: SystemLoadout) =>
  loadout.name || loadout.urlSource || loadout.url || "";

// A fleetyards loadout is kept here rather than on another site, so it opens
// here and names its kind where a link names its site.
const source = (loadout: SystemLoadout) => {
  if (loadout.system) return t("labels.loadout.system");

  return (
    loadout.urlSource ||
    (loadout.url ? undefined : t("labels.loadout.fleetyards"))
  );
};

const contents = (loadout: SystemLoadout) =>
  [source(loadout), loadout.paint?.name].filter(Boolean).join(" · ") ||
  undefined;

const icon = (loadout: SystemLoadout) => {
  if (loadout.system) return "fa-duotone fa-award";

  return loadout.url ? "fa-duotone fa-link" : "fa-duotone fa-crosshairs";
};

const badges = (loadout: SystemLoadout) =>
  loadout.active
    ? [
        {
          key: "active",
          label: t("labels.loadout.active"),
          variant: PillVariantsEnum.SUCCESS,
        },
      ]
    : [];

const queryClient = useQueryClient();

const { invalidateVehiclePage } = useVehicleMutations();

// The vehicle carries its active loadout, which the header's stats and badge
// are read from.
const onSettled = () =>
  Promise.all([
    queryClient.invalidateQueries({
      queryKey: getVehicleLoadoutsQueryKey(props.vehicle.id),
    }),
    invalidateVehiclePage(props.vehicle),
  ]);

const activateMutation = useActivateVehicleLoadout({ mutation: { onSettled } });

const deactivateMutation = useDeactivateVehicleLoadout({
  mutation: { onSettled },
});

const switching = computed(
  () => activateMutation.isPending.value || deactivateMutation.isPending.value,
);

// Nobody can delete a system loadout, so a click on the one flown is the way
// back to the stock parts.
const toggle = (loadout: SystemLoadout) => {
  if (switching.value) return;

  const target = { vehicleId: props.vehicle.id, id: loadout.id };
  if (!loadout.active) {
    activateMutation.mutate(target);
  } else if (loadout.system) {
    deactivateMutation.mutate(target);
  }
};

const hint = (loadout: SystemLoadout) => {
  if (!loadout.active) return t("labels.loadout.activateHint");

  return loadout.system
    ? t("labels.loadout.deactivateHint")
    : t("labels.loadout.activeHint");
};

const { openLoadoutView } = useVehicleModals();

const view = (loadout: SystemLoadout) => {
  openLoadoutView(props.vehicle, { editable: true, loadout });
};

const toVehicle = useVehicleRoute();

const loadoutsRoute = computed(() =>
  toVehicle("hangar-vehicle-loadouts", props.vehicle),
);
</script>

<template>
  <MetricsCard
    :title="t('nav.hangar.vehicleLoadouts')"
    :loading="isLoading"
    variant="slim"
    data-test="vehicle-overview-loadouts"
  >
    <p v-if="!isLoading && !all.length" class="overview-card-muted">
      {{ t("texts.vehicleOverview.noLoadouts") }}
    </p>

    <ul v-if="all.length" class="overview-loadouts" :aria-busy="switching">
      <li
        v-for="loadout in all"
        :key="loadout.id"
        class="overview-loadouts__item"
      >
        <!-- A click on a row switches that loadout on, which nothing else on
             the row says. -->
        <AddonOption
          v-tooltip="hint(loadout)"
          :name="name(loadout)"
          :icon="icon(loadout)"
          :contents="contents(loadout)"
          :badges="badges(loadout)"
          :selected="loadout.active"
          :test-id="`vehicle-overview-loadout-${loadout.id}`"
          class="overview-loadouts__option"
          @toggle="toggle(loadout)"
        />
        <Btn
          v-if="loadout.url"
          v-tooltip="t('actions.vehicleLoadout.viewLoadout')"
          :aria-label="t('actions.vehicleLoadout.viewLoadout')"
          :href="loadout.url"
          variant="ghost"
          :data-test="`vehicle-overview-loadout-${loadout.id}-view`"
        >
          <i class="fa-duotone fa-arrow-up-right-from-square" />
        </Btn>
        <Btn
          v-else
          v-tooltip="t('actions.vehicleLoadout.viewLoadout')"
          :aria-label="t('actions.vehicleLoadout.viewLoadout')"
          variant="ghost"
          :data-test="`vehicle-overview-loadout-${loadout.id}-view`"
          @click="view(loadout)"
        >
          <i class="fa-duotone fa-up-right-and-down-left-from-center" />
        </Btn>
      </li>
    </ul>

    <template #footer>
      <router-link :to="loadoutsRoute" class="overview-card-footer-link">
        {{ t("actions.hangar.manageLoadouts") }}
      </router-link>
    </template>
  </MetricsCard>
</template>

<style lang="scss" scoped>
@import "../card.scss";

.overview-loadouts {
  display: flex;
  flex-direction: column;
  gap: 8px;
  margin: 0 0 8px;
  padding: 0;
  list-style: none;

  &[aria-busy="true"] {
    cursor: progress;
  }

  &__item {
    display: flex;
    align-items: center;
    gap: 8px;
  }

  &__option {
    flex: 1;
    min-width: 0;
    padding: 8px 12px 8px 8px;
    gap: 12px;

    // The editor's thumbnail is sized for a store image; a card row only
    // carries the loadout's kind.
    :deep(.addon-option__image) {
      width: 40px;
      height: 40px;

      i,
      svg {
        font-size: 1.125rem;
      }
    }

    :deep(.addon-option__name) {
      font-size: 0.875rem;
      font-weight: 600;
    }

    :deep(.addon-option__contents) {
      font-size: 0.75rem;
    }
  }
}
</style>
