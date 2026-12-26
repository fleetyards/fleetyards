<script lang="ts">
export default {
  name: "VehicleLoadoutPaintTab",
};
</script>

<script lang="ts" setup>
import PickerCard from "@/shared/components/PickerCard/index.vue";
import RowsSkeleton from "@/shared/components/RowsSkeleton/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import type { ModelPaint } from "@/services/fyApi";

type Props = {
  paints: ModelPaint[];
  // The picked paint's id, or nothing for the ship's own.
  modelValue?: string;
  loading?: boolean;
  editable?: boolean;
};

const props = withDefaults(defineProps<Props>(), {
  modelValue: "",
  loading: false,
  editable: false,
});

const emit = defineEmits<{ "update:modelValue": [value: string] }>();

const { t } = useI18n();

const image = ({ media }: ModelPaint) => {
  const file = media.storeImage || media.angledViewColored || media.angledView;

  return file?.smallUrl || file?.url;
};

const shown = computed(() =>
  props.editable
    ? props.paints
    : props.paints.filter((paint) => paint.id === props.modelValue),
);
</script>

<template>
  <div
    class="loadout-paint-tab"
    :aria-busy="loading"
    data-test="vehicle-loadout-paint"
  >
    <p class="loadout-paint-tab__hint">
      {{ t("labels.vehicleLoadout.paint.hint") }}
    </p>
    <RowsSkeleton v-if="loading" :count="3" />
    <div v-else class="loadout-paint-tab__grid">
      <PickerCard
        v-if="editable || !modelValue"
        :name="t('labels.vehicleLoadout.paint.own')"
        :selected="!modelValue"
        :disabled="!editable"
        data-test="vehicle-loadout-paint-own"
        @toggle="emit('update:modelValue', '')"
      >
        <template #placeholder>
          <i class="fa-duotone fa-rocket" aria-hidden="true" />
        </template>
      </PickerCard>
      <PickerCard
        v-for="paint in shown"
        :key="paint.id"
        :name="paint.name"
        :image="image(paint)"
        :selected="paint.id === modelValue"
        :disabled="!editable"
        :data-test="`vehicle-loadout-paint-${paint.id}`"
        @toggle="emit('update:modelValue', paint.id)"
      />
    </div>
  </div>
</template>

<style lang="scss" scoped>
.loadout-paint-tab__hint {
  margin: 0 0 12px;
  color: var(--color-text-dim);
  font-size: 0.8125rem;
}

.loadout-paint-tab__grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(130px, 1fr));
  gap: 10px;
  // Leaves the ship beside it clear.
  max-width: 460px;

  // The editor lets the pointer through its panel to the holo behind it.
  > * {
    pointer-events: auto;
  }
}
</style>
