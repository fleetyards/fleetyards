<script lang="ts">
export default {
  name: "LogisticsInventoryCapacityFields",
};
</script>

<script lang="ts" setup>
import FormInput from "@/shared/components/base/FormInput/index.vue";
import { InputTypesEnum } from "@/shared/components/base/FormInput/types";
import { useI18n } from "@/shared/composables/useI18n";
import { roomCapacity, roomGiven } from "./capacity";

type Measure = string | number | null | undefined;

const capacityScu = defineModel<Measure>("capacityScu");
const dimensionX = defineModel<Measure>("dimensionX");
const dimensionY = defineModel<Measure>("dimensionY");
const dimensionZ = defineModel<Measure>("dimensionZ");

const { t } = useI18n();

const values = computed(() => ({
  capacityScu: capacityScu.value,
  dimensionX: dimensionX.value,
  dimensionY: dimensionY.value,
  dimensionZ: dimensionZ.value,
}));

// A room decides the capacity: what fits in it, worked out rather than typed.
const byRoom = computed(() => roomGiven(values.value));

watch(
  () => roomCapacity(values.value),
  (capacity) => {
    if (capacity !== undefined) capacityScu.value = capacity;
  },
);

// Length, width and height, as a ship's hold measures them.
const room = [
  { name: "dimensionX", model: dimensionX },
  { name: "dimensionY", model: dimensionY },
  { name: "dimensionZ", model: dimensionZ },
];
</script>

<template>
  <fieldset class="inventory-capacity-fields">
    <legend class="inventory-capacity-fields__legend">
      {{ t("labels.logistics.capacity.title") }}
    </legend>
    <p class="inventory-capacity-fields__hint">
      {{ t("labels.logistics.capacity.hint") }}
    </p>
    <FormInput
      v-model="capacityScu"
      name="capacityScu"
      :type="InputTypesEnum.NUMBER"
      :rules="byRoom ? undefined : 'numeric|min_value:1'"
      :label="t('labels.logistics.capacity.scu')"
      :readonly="byRoom"
      :info="byRoom ? t('labels.logistics.capacity.fromRoom') : undefined"
      :min="1"
      :step="1"
      suffix="SCU"
      no-placeholder
      data-test="inventory-capacity-scu"
    />
    <div class="inventory-capacity-fields__room">
      <FormInput
        v-for="{ name, model } in room"
        :key="name"
        v-model="model.value"
        :name="name"
        :type="InputTypesEnum.NUMBER"
        rules="min_value:1.25"
        :label="t(`labels.logistics.capacity.${name}`)"
        :min="1.25"
        :step="0.01"
        suffix="m"
        no-placeholder
        :data-test="`inventory-${name}`"
      />
    </div>
  </fieldset>
</template>

<style lang="scss" scoped>
.inventory-capacity-fields {
  margin: 0;
  padding: 0;
  border: 0;

  &__legend {
    margin-bottom: 0.25rem;
    font-size: 1rem;
    font-weight: 600;
  }

  &__hint {
    margin: 0 0 0.75rem;
    color: var(--body-color-secondary);
    font-size: 0.85rem;
  }

  &__room {
    display: grid;
    grid-template-columns: repeat(3, minmax(0, 1fr));
    gap: 0 0.75rem;
  }
}
</style>
