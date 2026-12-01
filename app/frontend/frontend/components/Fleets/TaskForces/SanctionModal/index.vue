<script lang="ts">
export default {
  name: "FleetTaskForceSanctionModal",
};
</script>

<script lang="ts" setup>
import Modal from "@/shared/components/AppModal/Inner/index.vue";
import { refDebounced } from "@vueuse/core";
import Btn from "@/shared/components/base/Btn/index.vue";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import Alert from "@/shared/components/base/Alert/index.vue";
import { AlertVariantsEnum } from "@/shared/components/base/Alert/types";
import Loader from "@/shared/components/Loader/index.vue";
import Emblem from "@/frontend/components/Fleets/TaskForces/Emblem/index.vue";
import {
  designationFor,
  emblemFor,
  theatersFor,
} from "@/frontend/components/Fleets/TaskForces/theaters";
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
  taskForces: FleetTaskForce[];
  taskForceSlug?: string;
};

const props = withDefaults(defineProps<Props>(), { taskForceSlug: undefined });

const { t } = useI18n();
const { displaySuccess, displayAlert } = useAppNotifications();
const comlink = useComlink();

const search = ref("");
const debouncedSearch = refDebounced(search, 300);

// The fleet list's cap per request; a member with more ships than that finds
// the rest by searching.
const { data: ownShips, isLoading } = useFleetVehicles(
  computed(() => props.fleetSlug),
  computed(() => ({
    perPage: "240",
    q: {
      memberIn: [props.username],
      ...(debouncedSearch.value
        ? { modelOrSerialCont: debouncedSearch.value }
        : {}),
    },
  })),
);

const searchable = computed(
  () =>
    !!search.value || (ownShips.value?.meta?.pagination?.totalCount ?? 0) > 12,
);

// A ship is stationed with one Task Force at a time, and a loaner or a bundled
// snub goes where its parent does.
const stationedIds = computed(
  () =>
    new Set(
      props.taskForces.flatMap((taskForce) =>
        taskForce.vehicles.map((entry) => entry.vehicle.id),
      ),
    ),
);

const ships = computed(() =>
  ((ownShips.value?.items ?? []) as VehiclePublic[]).filter(
    (vehicle) =>
      !vehicle.loaner &&
      !vehicle.bundled &&
      !stationedIds.value.has(vehicle.id),
  ),
);

const theaters = computed(() => theatersFor(props.taskForces));

const shipId = ref<string>();
const taskForceSlug = ref<string | undefined>(props.taskForceSlug);

watch(
  ships,
  (list) => {
    if (!shipId.value && list.length === 1) shipId.value = list[0].id;
  },
  { immediate: true },
);

const chosenShip = computed(() =>
  ships.value.find((vehicle) => vehicle.id === shipId.value),
);

const chosenTaskForce = computed(() =>
  props.taskForces.find((taskForce) => taskForce.slug === taskForceSlug.value),
);

const shipLabel = (vehicle: VehiclePublic) =>
  vehicle.name
    ? `${vehicle.name} · ${vehicle.model?.name}`
    : vehicle.model?.name;

const station = (taskForce: FleetTaskForce) => {
  const home = taskForce.homeLocation;
  const ships = t("taskForces.theater.ships", {
    count: taskForce.vehicles.length,
  });

  return home ? `${home.name} · ${ships}` : ships;
};

const mutation = useCreateFleetTaskForceVehicle();

const submit = async () => {
  if (!chosenShip.value || !chosenTaskForce.value) return;

  await mutation
    .mutateAsync({
      fleetSlug: props.fleetSlug,
      fleetTaskForceSlug: chosenTaskForce.value.slug,
      data: { vehicleId: chosenShip.value.id },
    })
    .then(() => {
      displaySuccess({
        text: t("taskForces.messages.sanction.success", {
          taskForce: chosenTaskForce.value?.name,
        }),
      });
      comlink.emit("fleet-task-forces-changed");
      comlink.emit("close-modal", true);
    })
    .catch((error) => {
      displayAlert({
        text:
          firstErrorMessageFrom(error) ??
          t("taskForces.messages.sanction.failure"),
      });
    });
};
</script>

<template>
  <Modal :title="t('taskForces.sanction.title')">
    <p class="sanction__intro">{{ t("taskForces.sanction.intro") }}</p>

    <FormInput
      v-if="searchable"
      v-model="search"
      name="search"
      :label="t('taskForces.request.search')"
      :placeholder="t('taskForces.request.search')"
      :no-label="true"
      :clearable="true"
      data-test="sanction-search"
    />

    <Loader v-if="isLoading" :loading="true" inline />

    <template v-else-if="ships.length">
      <fieldset class="sanction__group">
        <legend class="sanction__legend">
          {{ t("taskForces.sanction.ship") }}
        </legend>
        <label
          v-for="vehicle in ships"
          :key="vehicle.id"
          class="sanction__option"
          :class="{ 'sanction__option--picked': shipId === vehicle.id }"
          :data-test="`sanction-ship-${vehicle.id}`"
        >
          <input
            v-model="shipId"
            type="radio"
            name="ship"
            :value="vehicle.id"
          />
          <span class="sanction__option-name">{{ shipLabel(vehicle) }}</span>
        </label>
      </fieldset>

      <fieldset class="sanction__group">
        <legend class="sanction__legend">
          {{ t("taskForces.sanction.taskForce") }}
        </legend>
        <div
          v-for="theater in theaters"
          :key="theater.key ?? 'unstationed'"
          class="sanction__theater"
        >
          <span class="sanction__theater-name">
            {{ theater.system?.name ?? t("taskForces.unstationed") }}
          </span>
          <label
            v-for="(taskForce, index) in theater.taskForces"
            :key="taskForce.id"
            class="sanction__option sanction__option--task-force"
            :class="{
              'sanction__option--picked': taskForceSlug === taskForce.slug,
            }"
            :data-test="`sanction-task-force-${taskForce.slug}`"
          >
            <input
              v-model="taskForceSlug"
              type="radio"
              name="task-force"
              :value="taskForce.slug"
            />
            <Emblem :mark="emblemFor(theater.system, index)" :size="44" />
            <span class="sanction__option-text">
              <span class="sanction__option-name">{{ taskForce.name }}</span>
              <span class="sanction__option-meta">{{
                station(taskForce)
              }}</span>
            </span>
            <span class="sanction__code">
              {{ designationFor(theater.system, index) }}
            </span>
          </label>
        </div>
      </fieldset>

      <Alert
        v-if="chosenShip && chosenTaskForce"
        :variant="AlertVariantsEnum.INFO"
      >
        {{
          chosenTaskForce.homeSystem
            ? t("taskForces.sanction.visibility", {
                ship: chosenShip.name || chosenShip.model?.name,
                system: chosenTaskForce.homeSystem.name,
              })
            : t("taskForces.sanction.visibilityUnstationed", {
                ship: chosenShip.name || chosenShip.model?.name,
              })
        }}
      </Alert>
    </template>

    <p v-else class="sanction__empty" data-test="sanction-no-ships">
      {{ t("taskForces.sanction.noShips") }}
    </p>

    <template #footer>
      <Btn
        :disabled="!chosenShip || !chosenTaskForce"
        :loading="mutation.isPending.value"
        data-test="sanction-submit"
        @click="submit"
      >
        <i class="fa-light fa-shield-check" />
        {{ t("taskForces.actions.sanctionSubmit") }}
      </Btn>
    </template>
  </Modal>
</template>

<style lang="scss" scoped>
.sanction__intro {
  margin-top: 0;
}

.sanction__group {
  display: flex;
  flex-direction: column;
  gap: 8px;
  margin: 0 0 18px;
  padding: 0;
  border: 0;
}

.sanction__legend,
.sanction__theater-name {
  margin-bottom: 4px;
  padding: 0;
  color: var(--color-text-dim);
  font-family: "Orbitron", tahoma, sans-serif;
  font-size: 10px;
  letter-spacing: 0.16em;
  text-transform: uppercase;
}

.sanction__theater {
  display: flex;
  flex-direction: column;
  gap: 8px;

  & + & {
    margin-top: 10px;
  }
}

.sanction__option {
  display: grid;
  grid-template-columns: 20px minmax(0, 1fr);
  align-items: center;
  gap: 12px;
  padding: 12px 14px;
  border: 1px solid var(--color-edge-soft);
  border-radius: 12px;
  background: var(--color-control);
  cursor: pointer;

  &:hover {
    background: var(--color-control-hover);
  }

  input {
    width: 16px;
    height: 16px;
    margin: 0;
    accent-color: var(--color-primary);
  }
}

.sanction__option--task-force {
  grid-template-columns: 20px 44px minmax(0, 1fr) auto;
}

// The frame takes the accent at the same width: a selection, not a new border.
.sanction__option--picked {
  border-color: var(--color-primary);
  background: color-mix(in srgb, var(--color-primary) 10%, transparent);
}

.sanction__option-text {
  display: flex;
  flex-direction: column;
  min-width: 0;
}

.sanction__option-name {
  color: var(--color-lifted);
  font-weight: 600;
}

.sanction__option-meta {
  color: var(--color-text-dim);
  font-size: 0.8125rem;
}

.sanction__code {
  color: color-mix(in srgb, var(--color-primary) 55%, white);
  font-family: "Orbitron", tahoma, sans-serif;
  font-size: 11px;
  letter-spacing: 0.12em;
}

.sanction__empty {
  color: var(--color-text-dim);
}

@media (max-width: 575px) {
  .sanction__option--task-force {
    grid-template-columns: 20px minmax(0, 1fr);
  }

  .sanction__option--task-force .task-force-emblem,
  .sanction__code {
    display: none;
  }
}
</style>
