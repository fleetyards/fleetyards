<script lang="ts">
export default {
  name: "FleetTaskForcesPage",
};
</script>

<script lang="ts" setup>
import BreadCrumbs from "@/shared/components/BreadCrumbs/index.vue";
import { type Crumb } from "@/shared/components/BreadCrumbs/types";
import Heading from "@/shared/components/base/Heading/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import {
  BtnSizesEnum,
  BtnVariantsEnum,
} from "@/shared/components/base/Btn/types";
import Loader from "@/shared/components/Loader/index.vue";
import Empty from "@/shared/components/Empty/index.vue";
import { EmptyVariantsEnum } from "@/shared/components/Empty/types";
import Readout from "@/frontend/components/Fleets/TaskForces/Readout/index.vue";
import TheaterPanel from "@/frontend/components/Fleets/TaskForces/TheaterPanel/index.vue";
import {
  countsFor,
  theatersFor,
} from "@/frontend/components/Fleets/TaskForces/theaters";
import { useI18n } from "@/shared/composables/useI18n";
import { useComlink } from "@/shared/composables/useComlink";
import {
  type Fleet,
  type FleetMember,
  useFleetTaskForces,
} from "@/services/fyApi";

type Props = {
  fleet: Fleet;
  membership: FleetMember;
};

const props = defineProps<Props>();

const { t } = useI18n();
const comlink = useComlink();

const fleetSlug = computed(() => props.fleet.slug);

const canManage = computed(
  () => props.membership?.capabilities?.manageTaskForces ?? false,
);

const { data, isLoading, refetch } = useFleetTaskForces(fleetSlug);

const taskForces = computed(() => data.value?.items ?? []);

const theaters = computed(() => theatersFor(taskForces.value));

const readout = computed(() => {
  const counts = countsFor(taskForces.value);

  return [
    {
      key: "task-forces",
      label: t("taskForces.readout.taskForces"),
      value: taskForces.value.length,
      icon: "fa-duotone fa-flag-swallowtail",
    },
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
  ];
});

const openCreate = () => {
  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/Fleets/TaskForces/TaskForceModal/index.vue"),
    props: { fleetSlug: props.fleet.slug },
  });
};

const openSanction = () => {
  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/Fleets/TaskForces/SanctionModal/index.vue"),
    props: {
      fleetSlug: props.fleet.slug,
      username: props.membership.username,
      taskForces: taskForces.value,
    },
  });
};

const offChanged = ref<() => void>();

onMounted(() => {
  offChanged.value = comlink.on(
    "fleet-task-forces-changed",
    () => void refetch(),
  );
});

onUnmounted(() => {
  offChanged.value?.();
});

const crumbs = computed<Crumb[]>(() => [
  {
    to: { name: "fleet", params: { slug: props.fleet.slug } },
    label: props.fleet.name,
  },
]);
</script>

<template>
  <BreadCrumbs :crumbs="crumbs" />

  <Heading hero size="hero">
    {{ t("taskForces.headline") }}
  </Heading>

  <p class="task-forces-intro">{{ t("taskForces.intro") }}</p>

  <Teleport to="#header-right">
    <Btn
      v-if="taskForces.length"
      :size="BtnSizesEnum.MD"
      :variant="BtnVariantsEnum.GHOST"
      mobile-icon-only
      data-test="sanction-ship"
      @click="openSanction"
    >
      <i class="fa-light fa-shield-check" />
      {{ t("taskForces.actions.sanction") }}
    </Btn>
    <Btn
      v-if="canManage"
      :size="BtnSizesEnum.MD"
      mobile-icon-only
      data-test="create-task-force"
      @click="openCreate"
    >
      <i class="fa-light fa-plus" />
      {{ t("taskForces.actions.create") }}
    </Btn>
  </Teleport>

  <Loader :loading="isLoading" />

  <template v-if="taskForces.length">
    <Readout :items="readout" class="task-forces-readout" />

    <div class="task-forces-theaters">
      <TheaterPanel
        v-for="theater in theaters"
        :key="theater.key ?? 'unstationed'"
        :theater="theater"
        :fleet-slug="fleet.slug"
      />
    </div>
  </template>

  <Empty
    v-if="!isLoading && !taskForces.length"
    :variant="EmptyVariantsEnum.BOX"
    hide-actions
    data-test="task-forces-empty"
  >
    <template #headline>
      {{ t("taskForces.empty.headline") }}
    </template>

    <template #info>
      <p>{{ t("taskForces.empty.info") }}</p>
      <Btn v-if="canManage" @click="openCreate">
        <i class="fa-light fa-plus" />
        <span>{{ t("taskForces.actions.create") }}</span>
      </Btn>
    </template>
  </Empty>
</template>

<style lang="scss" scoped>
.task-forces-intro {
  max-width: 640px;
  margin-top: 0;
}

.task-forces-readout {
  margin-bottom: 24px;
}

.task-forces-theaters {
  display: flex;
  flex-direction: column;
  gap: 24px;
}
</style>
