<script lang="ts">
export default {
  name: "FleetTaskForcePage",
};
</script>

<script lang="ts" setup>
import BreadCrumbs from "@/shared/components/BreadCrumbs/index.vue";
import { type Crumb } from "@/shared/components/BreadCrumbs/types";
import Heading from "@/shared/components/base/Heading/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import BtnGroup from "@/shared/components/base/BtnGroup/index.vue";
import Empty from "@/shared/components/Empty/index.vue";
import { EmptyVariantsEnum } from "@/shared/components/Empty/types";
import BtnConfirm from "@/shared/components/base/BtnConfirm/index.vue";
import {
  BtnSizesEnum,
  BtnTonesEnum,
  BtnVariantsEnum,
} from "@/shared/components/base/Btn/types";
import Panel from "@/shared/components/base/Panel/index.vue";
import PanelHeading from "@/shared/components/base/Panel/Heading/index.vue";
import PanelBody from "@/shared/components/base/Panel/Body/index.vue";
import Markdown from "@/shared/components/Markdown/index.vue";
import Loader from "@/shared/components/Loader/index.vue";
import Emblem from "@/frontend/components/Fleets/TaskForces/Emblem/index.vue";
import Readout from "@/frontend/components/Fleets/TaskForces/Readout/index.vue";
import ShipRow from "@/frontend/components/Fleets/TaskForces/ShipRow/index.vue";
import Lineup from "@/frontend/components/Fleets/TaskForces/Lineup/index.vue";
import { useFleetNavAccess } from "@/frontend/composables/useFleetNavAccess";
import {
  countsFor,
  designationFor,
  emblemFor,
  theatersFor,
} from "@/frontend/components/Fleets/TaskForces/theaters";
import { useI18n } from "@/shared/composables/useI18n";
import { useComlink } from "@/shared/composables/useComlink";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { firstErrorMessageFrom } from "@/shared/utils/ApiErrors";
import {
  FleetTaskForceVehicleReadinessEnum,
  FleetTaskForceVehicleStatusEnum,
  type Fleet,
  type FleetMember,
  type FleetTaskForceVehicle,
  useFleetTaskForce,
  useFleetTaskForces,
  useAcceptFleetTaskForceVehicle,
  useDestroyFleetTaskForce,
  useDestroyFleetTaskForceVehicle,
  useUpdateFleetTaskForceVehicle,
} from "@/services/fyApi";

type Props = {
  fleet: Fleet;
  membership: FleetMember;
};

const props = defineProps<Props>();

const { t, l } = useI18n();
const comlink = useComlink();
const router = useRouter();
const route = useRoute();
const { displaySuccess, displayAlert } = useAppNotifications();

const fleetSlug = computed(() => props.fleet.slug);
const taskForceSlug = computed(() => String(route.params.taskForce));

const {
  data: taskForce,
  isLoading,
  isError,
  refetch,
} = useFleetTaskForce(fleetSlug, taskForceSlug);

const { data: allTaskForces, refetch: refetchAll } =
  useFleetTaskForces(fleetSlug);

const canManage = computed(
  () => props.membership?.capabilities?.manageTaskForces ?? false,
);

const username = computed(() => props.membership.username);

const { showEventsNav } = useFleetNavAccess(() => props.fleet);

const canManageEvents = computed(
  () => props.membership?.capabilities?.updateEvents ?? false,
);

// Fielding builds an event team, so it needs the events a Task Force officer
// may also run.
const canField = computed(
  () => canManage.value && canManageEvents.value && showEventsNav.value,
);

const lastFieldedAt = computed(() =>
  (taskForce.value?.vehicles ?? [])
    .map((entry) => entry.lastFieldedAt)
    .filter((value): value is string => !!value)
    .sort()
    .at(-1),
);

// The call sign follows the Task Force's place among those in its system,
// the way the overview counts it.
// Not before the list is in: guessing the first place would show TF-NYX-01
// for a moment on the third Task Force in Nyx.
const placement = computed(() => {
  const current = taskForce.value;
  if (!current || !allTaskForces.value) return undefined;

  const theater = theatersFor(allTaskForces.value.items).find(
    (candidate) => candidate.key === (current.homeSystem?.id ?? null),
  );
  const index =
    theater?.taskForces.findIndex((tf) => tf.id === current.id) ?? -1;
  if (index < 0) return undefined;

  return {
    designation: designationFor(current.homeSystem, index),
    mark: emblemFor(current.homeSystem, index),
  };
});

const station = computed(() => {
  const home = taskForce.value?.homeLocation;
  if (!home) return t("taskForces.unstationed");

  return [home.name, home.parentName].filter(Boolean).join(" · ");
});

const readout = computed(() => {
  const counts = countsFor(taskForce.value ? [taskForce.value] : []);

  return [
    {
      key: "ready",
      label: t("taskForces.readout.ready"),
      value: counts.ready,
      icon: "fa-duotone fa-shuttle-space",
    },
    {
      key: "reserve",
      label: t("taskForces.readout.reserve"),
      value: counts.reserve,
      icon: "fa-duotone fa-box-archive",
    },
    {
      key: "drydock",
      label: t("taskForces.readout.drydock"),
      value: counts.drydock,
      icon: "fa-duotone fa-screwdriver-wrench",
      danger: counts.drydock > 0,
    },
    {
      key: "awaiting",
      label: t("taskForces.readout.awaiting"),
      value: counts.awaiting,
      icon: "fa-duotone fa-hourglass-half",
      warning: counts.awaiting > 0,
    },
    {
      key: "system",
      label: t("taskForces.readout.system"),
      value: taskForce.value?.homeSystem?.name ?? "—",
      icon: "fa-duotone fa-solar-system",
    },
    {
      key: "lastFielded",
      label: t("taskForces.readout.lastFielded"),
      value: lastFieldedAt.value
        ? l(lastFieldedAt.value, "datetime.formats.date")
        : t("taskForces.readout.neverFielded"),
      icon: "fa-duotone fa-calendar-check",
    },
  ];
});

const isOwner = (entry: FleetTaskForceVehicle) =>
  entry.owner.username === username.value;

const isRequested = (entry: FleetTaskForceVehicle) =>
  entry.status === FleetTaskForceVehicleStatusEnum.requested;

const stationedIds = computed(() =>
  (allTaskForces.value?.items ?? []).flatMap((tf) =>
    tf.vehicles.map((entry) => entry.vehicle.id),
  ),
);

const refresh = () => {
  void refetch();
  void refetchAll();
};

const acceptMutation = useAcceptFleetTaskForceVehicle();
const destroyEntryMutation = useDestroyFleetTaskForceVehicle();
const updateEntryMutation = useUpdateFleetTaskForceVehicle();

// The row a request is out for, so only its own button spins.
const pendingId = ref<string>();

const READINESS = [
  {
    value: FleetTaskForceVehicleReadinessEnum.ready,
    icon: "fa-light fa-circle-check",
  },
  {
    value: FleetTaskForceVehicleReadinessEnum.reserve,
    icon: "fa-light fa-box-archive",
  },
  {
    value: FleetTaskForceVehicleReadinessEnum.drydock,
    icon: "fa-light fa-screwdriver-wrench",
  },
];

const setReadiness = async (
  entry: FleetTaskForceVehicle,
  readiness: FleetTaskForceVehicleReadinessEnum,
) => {
  if (entry.readiness === readiness) return;

  pendingId.value = entry.id;

  await updateEntryMutation
    .mutateAsync({
      fleetSlug: props.fleet.slug,
      fleetTaskForceSlug: taskForceSlug.value,
      id: entry.id,
      data: { readiness },
    })
    .then(() => {
      comlink.emit("fleet-task-forces-changed");
    })
    .catch(() => {
      displayAlert({ text: t("taskForces.messages.readiness.failure") });
    })
    .finally(() => {
      pendingId.value = undefined;
    });
};

const accept = async (entry: FleetTaskForceVehicle) => {
  pendingId.value = entry.id;

  await acceptMutation
    .mutateAsync({
      fleetSlug: props.fleet.slug,
      fleetTaskForceSlug: taskForceSlug.value,
      id: entry.id,
    })
    .then(() => {
      displaySuccess({ text: t("taskForces.messages.accept.success") });
      comlink.emit("fleet-task-forces-changed");
    })
    .catch((error) => {
      displayAlert({
        text:
          firstErrorMessageFrom(error) ??
          t("taskForces.messages.accept.failure"),
      });
    })
    .finally(() => {
      pendingId.value = undefined;
    });
};

const removeEntry = async (entry: FleetTaskForceVehicle) => {
  await destroyEntryMutation
    .mutateAsync({
      fleetSlug: props.fleet.slug,
      fleetTaskForceSlug: taskForceSlug.value,
      id: entry.id,
    })
    .then(() => {
      comlink.emit("fleet-task-forces-changed");
    })
    .catch(() => {
      displayAlert({ text: t("taskForces.messages.remove.failure") });
    });
};

const destroyMutation = useDestroyFleetTaskForce();

const destroy = async () => {
  await destroyMutation
    .mutateAsync({ fleetSlug: props.fleet.slug, slug: taskForceSlug.value })
    .then(() => {
      displaySuccess({ text: t("taskForces.messages.destroy.success") });
      // Away first: refetching here would ask for the Task Force just deleted.
      void router
        .push({ name: "fleet-task-forces", params: { slug: props.fleet.slug } })
        .then(() => comlink.emit("fleet-task-forces-changed"));
    })
    .catch(() => {
      displayAlert({ text: t("taskForces.messages.destroy.failure") });
    });
};

const openEdit = () => {
  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/Fleets/TaskForces/TaskForceModal/index.vue"),
    props: { fleetSlug: props.fleet.slug, taskForce: taskForce.value },
  });
};

const openSanction = () => {
  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/Fleets/TaskForces/SanctionModal/index.vue"),
    props: {
      fleetSlug: props.fleet.slug,
      username: username.value,
      taskForces: allTaskForces.value?.items ?? [],
      taskForceSlug: taskForceSlug.value,
    },
  });
};

const openField = () => {
  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/Fleets/TaskForces/FieldModal/index.vue"),
    props: { fleetSlug: props.fleet.slug, taskForce: taskForce.value },
  });
};

const openRequest = () => {
  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/Fleets/TaskForces/RequestShipModal/index.vue"),
    props: {
      fleetSlug: props.fleet.slug,
      username: username.value,
      taskForce: taskForce.value,
      stationedIds: stationedIds.value,
    },
  });
};

const offChanged = ref<() => void>();
const offLineupChanged = ref<() => void>();

onMounted(() => {
  offChanged.value = comlink.on("fleet-task-forces-changed", refresh);
  // The seats modal the lineup shares with flights says so this way.
  offLineupChanged.value = comlink.on("mission-children-changed", refresh);
});

onUnmounted(() => {
  offChanged.value?.();
  offLineupChanged.value?.();
});

const crumbs = computed<Crumb[]>(() => [
  {
    to: { name: "fleet", params: { slug: props.fleet.slug } },
    label: props.fleet.name,
  },
  {
    to: { name: "fleet-task-forces", params: { slug: props.fleet.slug } },
    label: t("taskForces.headline"),
  },
]);
</script>

<template>
  <BreadCrumbs :crumbs="crumbs" />

  <Loader :loading="isLoading" />

  <Empty
    v-if="isError && !taskForce"
    :variant="EmptyVariantsEnum.BOX"
    hide-actions
    data-test="task-force-not-found"
  >
    <template #headline>{{ t("taskForces.notFound.headline") }}</template>
    <template #info>
      <p>{{ t("taskForces.notFound.info") }}</p>
      <Btn :to="{ name: 'fleet-task-forces', params: { slug: fleet.slug } }">
        {{ t("taskForces.notFound.back") }}
      </Btn>
    </template>
  </Empty>

  <template v-if="taskForce">
    <div class="task-force-header">
      <Emblem v-if="placement" :mark="placement.mark" :size="64" />
      <div class="task-force-header__text">
        <span v-if="placement" class="task-force-header__code">
          {{ placement.designation }}
        </span>
        <Heading hero size="hero" class="task-force-header__title">
          {{ taskForce.name }}
        </Heading>
        <span class="task-force-header__station">
          <i class="fa-light fa-location-dot" aria-hidden="true" />
          {{ station }}
        </span>
      </div>
    </div>

    <p v-if="taskForce.shortDescription" class="task-force-summary">
      {{ taskForce.shortDescription }}
    </p>

    <Teleport to="#header-right">
      <Btn
        v-if="canManage"
        :size="BtnSizesEnum.MD"
        :variant="BtnVariantsEnum.GHOST"
        mobile-icon-only
        data-test="task-force-edit"
        @click="openEdit"
      >
        <i class="fa-light fa-pen" />
        {{ t("actions.edit") }}
      </Btn>
      <Btn
        v-if="canManage"
        :size="BtnSizesEnum.MD"
        :variant="BtnVariantsEnum.GHOST"
        mobile-icon-only
        data-test="task-force-request"
        @click="openRequest"
      >
        <i class="fa-light fa-paper-plane" />
        {{ t("taskForces.actions.request") }}
      </Btn>
      <Btn
        :size="BtnSizesEnum.MD"
        :variant="canField ? BtnVariantsEnum.GHOST : undefined"
        mobile-icon-only
        data-test="task-force-sanction"
        @click="openSanction"
      >
        <i class="fa-light fa-shield-check" />
        {{ t("taskForces.actions.sanction") }}
      </Btn>
      <Btn
        v-if="canField"
        :size="BtnSizesEnum.MD"
        mobile-icon-only
        data-test="task-force-field"
        @click="openField"
      >
        <i class="fa-light fa-calendar-plus" />
        {{ t("taskForces.actions.field") }}
      </Btn>
    </Teleport>

    <Readout :items="readout" class="task-force-readout" />

    <div class="task-force-columns">
      <Panel class="task-force-lineup">
        <PanelHeading>
          {{ t("taskForces.lineup.title") }}
          <template #subtitle>{{ t("taskForces.lineup.subtitle") }}</template>
        </PanelHeading>
        <PanelBody>
          <Lineup
            :fleet-slug="fleet.slug"
            :task-force="taskForce"
            :editable="canManage"
          />
        </PanelBody>
      </Panel>

      <div class="task-force-side">
        <Panel class="task-force-ships">
          <PanelHeading>
            {{ t("taskForces.ships.title") }}
            <template #subtitle>{{ t("taskForces.ships.subtitle") }}</template>
          </PanelHeading>
          <PanelBody class="task-force-ships__body">
            <ShipRow
              v-for="entry in taskForce.vehicles"
              :key="entry.id"
              :entry="entry"
            >
              <template v-if="isOwner(entry) || canManage" #actions>
                <template v-if="isRequested(entry) && isOwner(entry)">
                  <Btn
                    :loading="pendingId === entry.id"
                    :data-test="`task-force-accept-${entry.id}`"
                    @click="accept(entry)"
                  >
                    {{ t("taskForces.actions.accept") }}
                  </Btn>
                  <BtnConfirm
                    :variant="BtnVariantsEnum.GHOST"
                    :data-test="`task-force-decline-${entry.id}`"
                    @confirm="removeEntry(entry)"
                  >
                    {{ t("taskForces.actions.decline") }}
                  </BtnConfirm>
                </template>
                <BtnConfirm
                  v-else-if="isRequested(entry)"
                  :variant="BtnVariantsEnum.GHOST"
                  :data-test="`task-force-cancel-${entry.id}`"
                  @confirm="removeEntry(entry)"
                >
                  {{ t("taskForces.actions.cancelRequest") }}
                </BtnConfirm>
                <template v-else>
                  <BtnGroup
                    segmented
                    :size="BtnSizesEnum.SM"
                    :aria-label="t('taskForces.readiness.label')"
                    :data-test="`task-force-readiness-${entry.id}`"
                  >
                    <Btn
                      v-for="option in READINESS"
                      :key="option.value"
                      :active="entry.readiness === option.value"
                      :disabled="pendingId === entry.id"
                      :aria-label="t(`taskForces.readiness.${option.value}`)"
                      v-tooltip="t(`taskForces.readiness.${option.value}`)"
                      :data-test="`task-force-readiness-${entry.id}-${option.value}`"
                      @click="setReadiness(entry, option.value)"
                    >
                      <i :class="option.icon" />
                    </Btn>
                  </BtnGroup>
                  <BtnConfirm
                    :variant="BtnVariantsEnum.GHOST"
                    :tone="BtnTonesEnum.DANGER"
                    :data-test="`task-force-withdraw-${entry.id}`"
                    @confirm="removeEntry(entry)"
                  >
                    {{
                      isOwner(entry)
                        ? t("taskForces.actions.withdraw")
                        : t("taskForces.actions.remove")
                    }}
                  </BtnConfirm>
                </template>
              </template>
            </ShipRow>

            <p
              v-if="!taskForce.vehicles.length"
              class="task-force-ships__empty"
              data-test="task-force-no-ships"
            >
              {{ t("taskForces.noShips") }}
            </p>
          </PanelBody>
        </Panel>

        <Panel class="task-force-log" data-test="task-force-deployments">
          <PanelHeading>{{ t("taskForces.deployments.title") }}</PanelHeading>
          <PanelBody class="task-force-log__body">
            <router-link
              v-for="deployment in taskForce.deployments ?? []"
              :key="deployment.id"
              :to="{
                name: 'fleet-event',
                params: { slug: fleet.slug, event: deployment.slug },
              }"
              class="task-force-log__row"
            >
              <span class="task-force-log__date">
                {{
                  deployment.startsAt
                    ? l(deployment.startsAt, "datetime.formats.date")
                    : "—"
                }}
              </span>
              <span class="task-force-log__title">{{ deployment.title }}</span>
              <span class="task-force-log__status">
                {{ t(`labels.fleets.events.statuses.${deployment.status}`) }}
              </span>
            </router-link>
            <p
              v-if="!taskForce.deployments?.length"
              class="task-force-ships__empty"
            >
              {{ t("taskForces.deployments.empty") }}
            </p>
          </PanelBody>
        </Panel>

        <Panel v-if="taskForce.description" class="task-force-briefing">
          <PanelHeading>{{ t("taskForces.briefing") }}</PanelHeading>
          <PanelBody>
            <Markdown :source="taskForce.description" />
          </PanelBody>
        </Panel>
      </div>
    </div>

    <div v-if="canManage" class="task-force-danger">
      <BtnConfirm
        :variant="BtnVariantsEnum.GHOST"
        :tone="BtnTonesEnum.DANGER"
        data-test="task-force-destroy"
        @confirm="destroy"
      >
        <i class="fa-light fa-trash" />
        {{ t("taskForces.actions.destroy") }}
      </BtnConfirm>
    </div>
  </template>
</template>

<style lang="scss" scoped>
.task-force-header {
  display: flex;
  align-items: center;
  gap: 18px;
  margin-bottom: 8px;
}

.task-force-header__text {
  display: flex;
  flex-direction: column;
  gap: 4px;
  min-width: 0;
}

.task-force-header__code {
  color: color-mix(in srgb, var(--color-primary) 55%, white);
  font-family: "Orbitron", tahoma, sans-serif;
  font-size: 11px;
  letter-spacing: 0.16em;
}

.task-force-header__station {
  color: var(--color-text-dim);
}

.task-force-summary {
  max-width: 720px;
}

.task-force-readout {
  margin: 20px 0 24px;
}

.task-force-columns {
  display: flex;
  flex-wrap: wrap;
  align-items: flex-start;
  gap: 20px;
}

.task-force-lineup {
  flex: 999 1 560px;
  min-width: 0;
  margin: 0;
}

.task-force-side {
  display: flex;
  flex: 1 1 380px;
  flex-direction: column;
  gap: 20px;
  min-width: 0;

  > * {
    margin: 0;
  }
}

.task-force-log__body {
  display: flex;
  flex-direction: column;
}

.task-force-log__row {
  display: grid;
  grid-template-columns: 110px minmax(0, 1fr) auto;
  align-items: baseline;
  gap: 12px;
  padding: 10px 0;
  border-bottom: 1px solid var(--color-edge-faint);
  color: var(--color-text);
  text-decoration: none;

  &:last-of-type {
    border-bottom: 0;
  }

  &:hover .task-force-log__title {
    color: var(--color-lifted);
  }
}

.task-force-log__date {
  color: color-mix(in srgb, var(--color-primary) 55%, white);
  font-family: "Orbitron", tahoma, sans-serif;
  font-size: 11px;
  letter-spacing: 0.12em;
}

.task-force-log__status {
  color: var(--color-text-dim);
  font-size: 0.8125rem;
}

.task-force-ships__body {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.task-force-ships__empty {
  margin: 0;
  padding: 12px;
  border: 1px dashed var(--color-edge-soft);
  border-radius: 8px;
  color: var(--color-text-dim);
  text-align: center;
}

.task-force-danger {
  display: flex;
  justify-content: flex-end;
  margin-top: 24px;
}
</style>
