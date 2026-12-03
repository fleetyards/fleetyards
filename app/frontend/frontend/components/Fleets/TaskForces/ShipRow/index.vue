<script lang="ts">
export default {
  name: "FleetTaskForceShipRow",
};
</script>

<script lang="ts" setup>
import LazyImage from "@/shared/components/LazyImage/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import {
  FleetTaskForceVehicleReadinessEnum,
  FleetTaskForceVehicleStatusEnum,
  type FleetTaskForceVehicle,
} from "@/services/fyApi";

type Props = {
  entry: FleetTaskForceVehicle;
  compact?: boolean;
};

const props = withDefaults(defineProps<Props>(), { compact: false });

const { t, l } = useI18n();

const requested = computed(
  () => props.entry.status === FleetTaskForceVehicleStatusEnum.requested,
);

// A ship nobody has said yes to has no readiness of its own yet: what it shows
// is that it is waiting.
const state = computed(() =>
  requested.value ? "requested" : props.entry.readiness,
);

const stateLabel = computed(() =>
  requested.value
    ? t("taskForces.status.requested")
    : t(`taskForces.readiness.${props.entry.readiness}`),
);

const drydock = computed(
  () =>
    !requested.value &&
    props.entry.readiness === FleetTaskForceVehicleReadinessEnum.drydock,
);

const model = computed(() => props.entry.vehicle.model);

const imageUrl = computed(
  () => model.value?.angledView?.smallUrl || model.value?.image?.smallUrl,
);

// The ship's own name where its owner shows it; the model is the fallback and
// moves to the line below only when there is a name to stand above it.
const title = computed(() => props.entry.vehicle.name || model.value?.name);

const meta = computed(() => {
  const owner = requested.value
    ? t("taskForces.ship.requestedFrom", {
        username: props.entry.owner.username,
      })
    : t("taskForces.ship.owner", { username: props.entry.owner.username });

  return props.entry.vehicle.name && model.value?.name
    ? `${model.value.name} · ${owner}`
    : owner;
});

// When the ship last went out, so officers can rest the ones fielded most.
const fielded = computed(() =>
  props.entry.lastFieldedAt
    ? t("taskForces.ship.lastFielded", {
        date: l(props.entry.lastFieldedAt, "datetime.formats.date"),
      })
    : null,
);
</script>

<template>
  <div
    class="task-force-ship"
    :class="{
      'task-force-ship--requested': requested,
      'task-force-ship--drydock': drydock,
      'task-force-ship--compact': compact,
    }"
    :data-test="`task-force-ship-${entry.id}`"
  >
    <LazyImage
      :src="imageUrl"
      :alt="model?.name"
      class="task-force-ship__image"
    />
    <div class="task-force-ship__text">
      <span class="task-force-ship__name">{{ title }}</span>
      <span class="task-force-ship__meta">{{ meta }}</span>
      <span
        v-if="fielded"
        class="task-force-ship__meta"
        data-test="task-force-ship-fielded"
      >
        {{ fielded }}
      </span>
    </div>
    <span
      class="task-force-ship__status"
      :class="`task-force-ship__status--${state}`"
      data-test="task-force-ship-status"
    >
      <span class="task-force-ship__dot" aria-hidden="true" />
      {{ stateLabel }}
    </span>
    <div v-if="$slots.actions" class="task-force-ship__actions">
      <slot name="actions" />
    </div>
  </div>
</template>

<style lang="scss" scoped>
.task-force-ship {
  display: grid;
  grid-template-columns: 88px minmax(0, 1fr) auto;
  align-items: center;
  gap: 14px;
  padding: 10px;
  border: 1px solid var(--color-edge-faint);
  border-radius: 8px;
  background: var(--color-gray-black);

  &:has(.task-force-ship__actions) {
    grid-template-columns: 88px minmax(0, 1fr) auto auto;
  }
}

// Dashed, not recoloured: a ship nobody has said yes to yet is not in the
// Task Force, and the frame says so before the status does.
.task-force-ship--requested {
  border-style: dashed;
  border-color: rgb(250 104 0 / 0.55);

  .task-force-ship__image {
    opacity: 0.55;
  }
}

// Out of action: the ship stays listed, greyed, so the Task Force still shows
// what it will have once the repair is done.
.task-force-ship--drydock {
  .task-force-ship__image {
    opacity: 0.45;
    filter: grayscale(1);
  }
}

.task-force-ship--compact {
  grid-template-columns: 72px minmax(0, 1fr) auto;
}

.task-force-ship__image {
  width: 100%;
  aspect-ratio: 16 / 9;
  border-radius: 6px;
  overflow: hidden;
}

.task-force-ship__text {
  display: flex;
  flex-direction: column;
  min-width: 0;
}

.task-force-ship__name {
  overflow: hidden;
  color: var(--color-lifted);
  font-weight: 600;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.task-force-ship__meta {
  overflow: hidden;
  color: var(--color-text-dim);
  font-size: 0.8125rem;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.task-force-ship__status {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  font-family: "Orbitron", tahoma, sans-serif;
  font-size: 9.5px;
  letter-spacing: 0.14em;
  text-transform: uppercase;
  white-space: nowrap;
}

.task-force-ship__status--ready {
  color: var(--color-success);
}

.task-force-ship__status--reserve {
  color: color-mix(in srgb, var(--color-primary) 55%, white);
}

.task-force-ship__status--drydock {
  color: var(--color-danger);
}

.task-force-ship__status--requested {
  color: var(--color-warning);
}

.task-force-ship__dot {
  display: inline-block;
  width: 7px;
  height: 7px;
  border-radius: 50%;
  background: currentcolor;
}

.task-force-ship__actions {
  display: flex;
  gap: 6px;
}

// A phone has no room for the status beside the name; it goes under it.
@media (max-width: 575px) {
  .task-force-ship,
  .task-force-ship:has(.task-force-ship__actions) {
    grid-template-columns: 72px minmax(0, 1fr);
  }

  .task-force-ship__status,
  .task-force-ship__actions {
    grid-column: 2;
  }

  .task-force-ship__actions {
    flex-wrap: wrap;
  }
}
</style>
