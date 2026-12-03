<script lang="ts">
export default {
  name: "FleetTaskForceSourceSelect",
};
</script>

<script lang="ts" setup>
import BaseSelect from "@/shared/components/base/Select/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { useFeatures } from "@/frontend/composables/useFeatures";
import { suggestTaskForces } from "@/frontend/components/Fleets/TaskForces/suggestions";
import {
  FeatureFlagName,
  useFleetTaskForces,
  type Fleet,
  type FilterOption,
  type FleetTaskForce,
  type LocationLink,
} from "@/services/fyApi";

type Props = {
  fleet: Fleet;
  // The system the op takes place in: the Task Forces stationed there are
  // offered first.
  system?: LocationLink | null;
  modelValue?: string | null;
  name?: string;
};

const props = withDefaults(defineProps<Props>(), {
  system: null,
  modelValue: null,
  name: "sourceTaskForceId",
});

const emit = defineEmits<{
  "update:modelValue": [value: string | null];
  pick: [taskForce: FleetTaskForce, previous: FleetTaskForce | undefined];
}>();

const { t } = useI18n();

const { isFleetFeatureEnabled } = useFeatures();

const enabled = computed(() =>
  isFleetFeatureEnabled(props.fleet, FeatureFlagName.FLEET_TASK_FORCES),
);

const { data } = useFleetTaskForces(
  computed(() => props.fleet.slug),
  {
    query: { enabled },
  },
);

const suggestion = computed(() =>
  suggestTaskForces(data.value?.items ?? [], props.system?.id),
);

const items = computed(() =>
  enabled.value
    ? [...suggestion.value.stationed, ...suggestion.value.elsewhere]
    : [],
);

const options = computed<FilterOption[]>(() =>
  items.value.map((taskForce) => ({
    value: taskForce.id,
    label: taskForce.homeSystem
      ? `${taskForce.name} · ${taskForce.homeSystem.name}`
      : taskForce.name,
  })),
);

const info = computed(() => {
  if (props.system && suggestion.value.stationed.length) {
    return t("taskForces.source.stationedHint", {
      count: suggestion.value.stationed.length,
      system: props.system.name,
    });
  }

  return t("taskForces.source.hint");
});

const selected = computed({
  get: () => props.modelValue,
  set: (value: string | null) => {
    const previous = items.value.find((item) => item.id === props.modelValue);

    emit("update:modelValue", value ?? null);

    const taskForce = items.value.find((item) => item.id === value);
    if (taskForce) emit("pick", taskForce, previous);
  },
});
</script>

<template>
  <BaseSelect
    v-if="options.length"
    v-model="selected"
    :options="options"
    :name="props.name"
    :label="t('taskForces.source.label')"
    :info="info"
    nullable
    unsorted
    data-test="task-force-source"
  />
</template>
