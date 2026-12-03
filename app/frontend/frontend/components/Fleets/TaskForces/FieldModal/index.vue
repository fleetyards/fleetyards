<script lang="ts">
export default {
  name: "FleetTaskForceFieldModal",
};
</script>

<script lang="ts" setup>
import Modal from "@/shared/components/AppModal/Inner/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import Loader from "@/shared/components/Loader/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { useComlink } from "@/shared/composables/useComlink";
import { fieldableCount } from "@/frontend/components/Fleets/TaskForces/suggestions";
import {
  type FleetEvent,
  type FleetTaskForce,
  useCreateFleetEventTeam,
  useFleetEvents,
} from "@/services/fyApi";

type Props = {
  fleetSlug: string;
  taskForce: FleetTaskForce;
};

const props = defineProps<Props>();

const { t, l } = useI18n();
const { displaySuccess, displayAlert } = useAppNotifications();
const comlink = useComlink();
const router = useRouter();

const { data, isLoading } = useFleetEvents(
  computed(() => props.fleetSlug),
  { upcoming: true },
);

const systemId = computed(() => props.taskForce.homeSystem?.id);

const inSystem = (event: FleetEvent) =>
  !!systemId.value && event.linkedSystem?.id === systemId.value;

// The ops in the Task Force's own system first: those are what it is
// stationed for. The rest keep their order by date.
const events = computed(() => {
  const items = data.value?.items ?? [];

  return [...items.filter(inSystem), ...items.filter((e) => !inSystem(e))];
});

const ships = computed(() => fieldableCount(props.taskForce));

const createMutation = useCreateFleetEventTeam();

const pendingSlug = ref<string>();

const field = async (event: FleetEvent) => {
  pendingSlug.value = event.slug;

  await createMutation
    .mutateAsync({
      fleetSlug: props.fleetSlug,
      fleetEventSlug: event.slug,
      data: {
        title: props.taskForce.name,
        sourceTaskForceId: props.taskForce.id,
      },
    })
    .then(() => {
      displaySuccess({
        text: t("taskForces.field.success", { event: event.title }),
      });
      comlink.emit("fleet-task-forces-changed");
      comlink.emit("close-modal", true);
      void router.push({
        name: "fleet-event",
        params: { slug: props.fleetSlug, event: event.slug },
      });
    })
    .catch(() => {
      displayAlert({ text: t("taskForces.field.failure") });
    })
    .finally(() => {
      pendingSlug.value = undefined;
    });
};
</script>

<template>
  <Modal :title="t('taskForces.field.title', { taskForce: taskForce.name })">
    <p class="field-intro">
      {{ t("taskForces.field.intro", { count: ships }) }}
    </p>

    <Loader :loading="isLoading" />

    <ul v-if="events.length" class="field-events">
      <li
        v-for="event in events"
        :key="event.id"
        class="field-event"
        :data-test="`task-force-field-${event.slug}`"
      >
        <div class="field-event__text">
          <span class="field-event__title">{{ event.title }}</span>
          <span class="field-event__meta">
            {{
              event.startsAt ? l(event.startsAt, "datetime.formats.short") : ""
            }}
            <template v-if="event.location"> · {{ event.location }}</template>
          </span>
        </div>
        <span v-if="inSystem(event)" class="field-event__here">
          <i class="fa-light fa-location-crosshairs" aria-hidden="true" />
          {{
            t("taskForces.field.inSystem", {
              system: taskForce.homeSystem?.name,
            })
          }}
        </span>
        <Btn
          :loading="pendingSlug === event.slug"
          :disabled="!!pendingSlug && pendingSlug !== event.slug"
          @click="field(event)"
        >
          {{ t("taskForces.field.submit") }}
        </Btn>
      </li>
    </ul>
    <p v-else-if="!isLoading" class="field-empty">
      {{ t("taskForces.field.noEvents") }}
    </p>
  </Modal>
</template>

<style lang="scss" scoped>
.field-intro {
  margin: 0 0 16px;
  color: var(--color-text-dim);
}

.field-events {
  display: flex;
  flex-direction: column;
  gap: 8px;
  margin: 0;
  padding: 0;
  list-style: none;
}

.field-event {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 12px;
  padding: 10px 12px;
  border: 1px solid var(--color-edge-faint);
  border-radius: 8px;
  background: var(--color-gray-black);
}

.field-event__text {
  display: flex;
  flex: 1;
  flex-direction: column;
  min-width: 0;
}

.field-event__title {
  color: var(--color-lifted);
  font-weight: 600;
}

.field-event__meta {
  color: var(--color-text-dim);
  font-size: 0.8125rem;
}

.field-event__here {
  color: var(--color-success);
  font-size: 0.8125rem;
  white-space: nowrap;
}

.field-empty {
  margin: 0;
  color: var(--color-text-dim);
}
</style>
