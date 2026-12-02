<script lang="ts">
export default {
  name: "FleetTaskForceCard",
};
</script>

<script lang="ts" setup>
import type { RouteLocationRaw } from "vue-router";
import Panel from "@/shared/components/base/Panel/index.vue";
import PanelHeading from "@/shared/components/base/Panel/Heading/index.vue";
import PanelBody from "@/shared/components/base/Panel/Body/index.vue";
import { HeadingLevelEnum } from "@/shared/components/base/Heading/types";
import { PanelVariantsEnum } from "@/shared/components/base/Panel/types";
import Emblem from "@/frontend/components/Fleets/TaskForces/Emblem/index.vue";
import ShipRow from "@/frontend/components/Fleets/TaskForces/ShipRow/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import type { FleetTaskForce } from "@/services/fyApi";

type Props = {
  taskForce: FleetTaskForce;
  designation: string;
  mark: string;
  to: RouteLocationRaw;
};

const props = defineProps<Props>();

const { t } = useI18n();

const station = computed(() => {
  const home = props.taskForce.homeLocation;
  if (!home) return t("taskForces.unstationed");

  return home.parentName ? `${home.name} · ${home.parentName}` : home.name;
});
</script>

<template>
  <Panel
    :variant="PanelVariantsEnum.SLIM"
    fill-height
    class="task-force-card"
    :data-test="`task-force-card-${taskForce.slug}`"
  >
    <PanelHeading compact divider :level="HeadingLevelEnum.H3">
      <template #leading>
        <Emblem :mark="mark" />
      </template>
      <template #default>
        <router-link :to="to">{{ taskForce.name }}</router-link>
      </template>
      <template #subtitle>
        <span class="task-force-card__code">{{ designation }}</span>
        <span>{{ station }}</span>
      </template>
    </PanelHeading>
    <PanelBody rounded="bottom" class="task-force-card__body">
      <p v-if="taskForce.shortDescription" class="task-force-card__summary">
        {{ taskForce.shortDescription }}
      </p>
      <ShipRow
        v-for="entry in taskForce.vehicles"
        :key="entry.id"
        :entry="entry"
      />
      <p
        v-if="!taskForce.vehicles.length"
        class="task-force-card__empty"
        data-test="task-force-card-empty"
      >
        {{ t("taskForces.noShips") }}
      </p>
    </PanelBody>
  </Panel>
</template>

<style lang="scss" scoped>
.task-force-card__body {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.task-force-card__code {
  color: color-mix(in srgb, var(--color-primary) 55%, white);
  font-family: "Orbitron", tahoma, sans-serif;
  font-size: 11px;
  letter-spacing: 0.12em;
}

.task-force-card__summary {
  margin: 0 0 4px;
  color: var(--color-text);
}

.task-force-card__empty {
  margin: 0;
  padding: 12px;
  border: 1px dashed var(--color-edge-soft);
  border-radius: 8px;
  color: var(--color-text-dim);
  text-align: center;
}
</style>
