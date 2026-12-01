<script lang="ts">
export default {
  name: "FleetTaskForceRequestShipModal",
};
</script>

<script lang="ts" setup>
import { refDebounced } from "@vueuse/core";
import Modal from "@/shared/components/AppModal/Inner/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import Loader from "@/shared/components/Loader/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { useComlink } from "@/shared/composables/useComlink";
import { firstErrorMessageFrom } from "@/shared/utils/ApiErrors";
import {
  type FleetTaskForce,
  type VehiclePublic,
  useFleetVehicles,
  useCreateFleetTaskForceVehicle,
} from "@/services/fyApi";

type Props = {
  fleetSlug: string;
  username: string;
  taskForce: FleetTaskForce;
  // Every ship a Task Force of the fleet already holds or has asked for.
  stationedIds: string[];
};

const props = defineProps<Props>();

const { t } = useI18n();
const { displaySuccess, displayAlert } = useAppNotifications();
const comlink = useComlink();

const search = ref("");
const debouncedSearch = refDebounced(search, 300);

const { data: fleetShips, isLoading } = useFleetVehicles(
  computed(() => props.fleetSlug),
  computed(() => ({
    perPage: "30",
    q: debouncedSearch.value
      ? { modelOrSerialCont: debouncedSearch.value }
      : {},
  })),
);

// The officer's own ships go in through the sanction, not a request to
// themselves.
const askable = computed(() => {
  const stationed = new Set(props.stationedIds);

  return ((fleetShips.value?.items ?? []) as VehiclePublic[]).filter(
    (vehicle) =>
      !vehicle.loaner &&
      !vehicle.bundled &&
      vehicle.username !== props.username &&
      !stationed.has(vehicle.id),
  );
});

const asked = ref(new Set<string>());

const shipLabel = (vehicle: VehiclePublic) =>
  vehicle.name
    ? `${vehicle.name} · ${vehicle.model?.name}`
    : vehicle.model?.name;

const mutation = useCreateFleetTaskForceVehicle();

const ask = async (vehicle: VehiclePublic) => {
  await mutation
    .mutateAsync({
      fleetSlug: props.fleetSlug,
      fleetTaskForceSlug: props.taskForce.slug,
      data: { vehicleId: vehicle.id },
    })
    .then(() => {
      asked.value = new Set([...asked.value, vehicle.id]);
      displaySuccess({
        text: t("taskForces.messages.request.success", {
          username: vehicle.username,
        }),
      });
      comlink.emit("fleet-task-forces-changed");
    })
    .catch((error) => {
      displayAlert({
        text:
          firstErrorMessageFrom(error) ??
          t("taskForces.messages.request.failure"),
      });
    });
};
</script>

<template>
  <Modal :title="t('taskForces.request.title', { taskForce: taskForce.name })">
    <p class="request__intro">{{ t("taskForces.request.intro") }}</p>

    <FormInput
      v-model="search"
      name="search"
      :label="t('taskForces.request.search')"
      :placeholder="t('taskForces.request.search')"
      :no-label="true"
      :clearable="true"
      data-test="request-search"
    />

    <Loader v-if="isLoading" :loading="true" inline />

    <ul v-else-if="askable.length" class="request__list">
      <li
        v-for="vehicle in askable"
        :key="vehicle.id"
        class="request__row"
        :data-test="`request-ship-${vehicle.id}`"
      >
        <span class="request__text">
          <span class="request__name">{{ shipLabel(vehicle) }}</span>
          <span class="request__owner">{{ vehicle.username }}</span>
        </span>
        <Btn
          :disabled="asked.has(vehicle.id)"
          :loading="mutation.isPending.value"
          @click="ask(vehicle)"
        >
          {{
            asked.has(vehicle.id)
              ? t("taskForces.request.asked")
              : t("taskForces.actions.ask")
          }}
        </Btn>
      </li>
    </ul>

    <p v-else class="request__empty" data-test="request-no-ships">
      {{ t("taskForces.request.noShips") }}
    </p>
  </Modal>
</template>

<style lang="scss" scoped>
.request__intro {
  margin-top: 0;
}

.request__list {
  display: flex;
  flex-direction: column;
  margin: 0;
  padding: 0;
  list-style: none;
}

.request__row {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  padding: 8px 0;
  border-bottom: 1px solid var(--color-edge-faint);
}

.request__text {
  display: flex;
  flex-direction: column;
  min-width: 0;
}

.request__name {
  color: var(--color-lifted);
}

.request__owner {
  color: var(--color-text-dim);
  font-size: 0.8125rem;
}

.request__empty {
  color: var(--color-text-dim);
}
</style>
