<script lang="ts">
export default {
  name: "FleetTaskForceTheaterPanel",
};
</script>

<script lang="ts" setup>
import Panel from "@/shared/components/base/Panel/index.vue";
import PanelBody from "@/shared/components/base/Panel/Body/index.vue";
import OrbitMap from "@/frontend/components/Fleets/TaskForces/OrbitMap/index.vue";
import TaskForceCard from "@/frontend/components/Fleets/TaskForces/TaskForceCard/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import {
  countsFor,
  designationFor,
  emblemFor,
  type Theater,
} from "@/frontend/components/Fleets/TaskForces/theaters";

type Props = {
  theater: Theater;
  fleetSlug: string;
};

const props = defineProps<Props>();

const { t } = useI18n();

const headingId = computed(() => `theater-${props.theater.key ?? "none"}`);

const name = computed(
  () => props.theater.system?.name ?? t("taskForces.unstationed"),
);

// One marker per place, however many Task Forces share it.
const markers = computed(() => {
  const seen = new Set<string | null>();

  return props.theater.taskForces.flatMap((taskForce) => {
    const bodyId = taskForce.homeBody?.id ?? null;
    if (seen.has(bodyId)) return [];

    seen.add(bodyId);
    return [{ bodyId }];
  });
});

const summary = computed(() => {
  const counts = countsFor(props.theater.taskForces);
  const parts = [
    t("taskForces.theater.taskForces", {
      count: props.theater.taskForces.length,
    }),
    t("taskForces.theater.stationed", { count: counts.stationed }),
  ];

  if (counts.drydock) {
    parts.push(t("taskForces.theater.drydock", { count: counts.drydock }));
  }

  if (counts.awaiting) {
    parts.push(t("taskForces.theater.awaiting", { count: counts.awaiting }));
  }

  return parts.join(" · ");
});
</script>

<template>
  <Panel
    class="theater"
    :aria-labelledby="headingId"
    :data-test="`theater-${theater.system?.slug ?? 'unstationed'}`"
  >
    <PanelBody class="theater__body">
      <header class="theater__header">
        <div class="theater__title">
          <span class="theater__label">
            {{
              theater.system
                ? t("taskForces.theater.label")
                : t("taskForces.theater.unstationedLabel")
            }}
          </span>
          <h2 :id="headingId" class="theater__name">{{ name }}</h2>
          <span class="theater__summary">{{ summary }}</span>
        </div>
        <OrbitMap
          v-if="theater.system"
          :system-slug="theater.system.slug"
          :markers="markers"
        />
      </header>

      <div class="theater__cards">
        <TaskForceCard
          v-for="(taskForce, index) in theater.taskForces"
          :key="taskForce.id"
          :task-force="taskForce"
          :designation="designationFor(theater.system, index)"
          :mark="emblemFor(theater.system, index)"
          :to="{
            name: 'fleet-task-force',
            params: { slug: fleetSlug, taskForce: taskForce.slug },
          }"
        />
      </div>
    </PanelBody>
  </Panel>
</template>

<style lang="scss" scoped>
.theater__body {
  display: flex;
  flex-direction: column;
  gap: 22px;
  padding: 26px 28px;
}

.theater__header {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  gap: 20px;
}

/*
 * Corner brackets, as a targeting frame draws them: the one flourish the
 * theater heading carries, so it reads as a readout rather than a title.
 */
.theater__title {
  position: relative;
  display: flex;
  flex-direction: column;
  gap: 6px;
  padding: 6px 12px;

  &::before,
  &::after {
    position: absolute;
    width: 18px;
    height: 18px;
    border-color: color-mix(in srgb, var(--color-primary) 70%, transparent);
    border-style: solid;
    content: "";
    pointer-events: none;
  }

  &::before {
    top: -6px;
    left: -6px;
    border-width: 2px 0 0 2px;
  }

  &::after {
    right: -6px;
    bottom: -6px;
    border-width: 0 2px 2px 0;
  }
}

.theater__label {
  color: var(--color-text-dim);
  font-family: "Orbitron", tahoma, sans-serif;
  font-size: 10px;
  letter-spacing: 0.16em;
  text-transform: uppercase;
}

.theater__name {
  margin: 0;
  color: var(--color-lifted);
  font-family: "Orbitron", tahoma, sans-serif;
  font-size: 30px;
  font-weight: 500;
  letter-spacing: 0.22em;
  text-transform: uppercase;
}

.theater__summary {
  color: var(--color-text-dim);
  font-size: 0.8125rem;
}

.theater__cards {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(min(100%, 380px), 1fr));
  gap: 16px;
}

@media (max-width: 575px) {
  .theater__body {
    padding: 18px;
  }

  .theater__name {
    font-size: 22px;
  }
}
</style>
