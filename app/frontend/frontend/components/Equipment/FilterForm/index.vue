<script lang="ts">
export default {
  name: "EquipmentFilterForm",
};
</script>

<script lang="ts" setup>
import { useListFilterKeys } from "@/shared/components/FilteredList/filterKeys";
import { keptOptions } from "@/frontend/utils/Filters";
import BaseSelect from "@/shared/components/base/Select/index.vue";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { useEquipmentFilters } from "@/frontend/composables/useEquipmentFilters";
import {
  type EquipmentQuery,
  type FilterOption,
  useEquipmentGradesFilters,
  useEquipmentItemTypesFilters,
  useEquipmentManufacturersFilters,
  useEquipmentSizesFilters,
  useEquipmentSlotsFilters,
  useEquipmentSubTypesFilters,
  useEquipmentTypesFilters,
  useEquipmentWeaponClassesFilters,
} from "@/services/fyApi";

const { t } = useI18n();

// A single value in the URL comes back from `route.query` as a string, not an
// array, so a multi-select handed one straight through gets a string where it
// expects a list. Every click-to-filter link in a row lands on exactly that.
const asList = <T extends string>(value: unknown): T[] => {
  if (Array.isArray(value)) return value as T[];

  return value ? [value as T] : [];
};

const prefillFormValues = (): EquipmentQuery => ({
  nameOrSlugCont: filters.value.nameOrSlugCont,
  manufacturerSlugIn: asList(filters.value.manufacturerSlugIn),
  equipmentTypeIn: asList(filters.value.equipmentTypeIn),
  itemTypeIn: asList(filters.value.itemTypeIn),
  subTypeIn: asList(filters.value.subTypeIn),
  weaponClassIn: asList(filters.value.weaponClassIn),
  slotIn: asList(filters.value.slotIn),
  sizeIn: asList(filters.value.sizeIn),
  gradeIn: asList(filters.value.gradeIn),
});

const setupForm = () => {
  form.value = prefillFormValues();
};

const { filter, resetFilter, isFilterSelected, filters } =
  useEquipmentFilters(setupForm);

const form = ref<EquipmentQuery>(prefillFormValues());

watch(
  () => form.value,
  () => filter(form.value),
  { deep: true },
);

const handleSubmit = () => {
  filter(form.value);
};

const { data: types } = useEquipmentTypesFilters();

// Narrowed by the chosen types: unnarrowed the list is over a hundred item
// types, most of them clothing, which buries the dozen a weapon search wants.
// The rest follow, because each type runs its own scale and vocabulary -- a
// weapon has no slot, armour no weapon class.
const equipmentTypeParams = computed(() => {
  const chosen = form.value.equipmentTypeIn || [];

  return chosen.length ? { q: { equipmentTypeIn: chosen } } : {};
});

const { data: itemTypes } = useEquipmentItemTypesFilters(equipmentTypeParams);
const { data: sizes } = useEquipmentSizesFilters(equipmentTypeParams);
const { data: grades } = useEquipmentGradesFilters(equipmentTypeParams);
const { data: subTypes } = useEquipmentSubTypesFilters(equipmentTypeParams);
const { data: weaponClasses } =
  useEquipmentWeaponClassesFilters(equipmentTypeParams);
const { data: slots } = useEquipmentSlotsFilters(equipmentTypeParams);
const { data: manufacturers } =
  useEquipmentManufacturersFilters(equipmentTypeParams);

// A value the control cannot show is one the reader cannot remove, so a type
// dropped from the selection takes the values only it offered with it.
// Only once options have arrived: pruning before the answer would clear a
// selection restored from the URL. An answer that is empty still prunes -- a
// type with no item types leaves nothing selectable. Immediate, because an
// answer already in the cache is never a change.
const pruneToOptions = (
  key:
    | "manufacturerSlugIn"
    | "itemTypeIn"
    | "sizeIn"
    | "gradeIn"
    | "subTypeIn"
    | "weaponClassIn"
    | "slotIn",
  options?: FilterOption[],
) => {
  const kept = keptOptions(form.value[key], options);

  if (kept) {
    form.value = { ...form.value, [key]: kept };
  }
};

watch(
  manufacturers,
  (options) => pruneToOptions("manufacturerSlugIn", options),
  { immediate: true },
);
watch(itemTypes, (options) => pruneToOptions("itemTypeIn", options), {
  immediate: true,
});
watch(sizes, (options) => pruneToOptions("sizeIn", options), {
  immediate: true,
});
watch(grades, (options) => pruneToOptions("gradeIn", options), {
  immediate: true,
});
watch(subTypes, (options) => pruneToOptions("subTypeIn", options), {
  immediate: true,
});
watch(weaponClasses, (options) => pruneToOptions("weaponClassIn", options), {
  immediate: true,
});
watch(slots, (options) => pruneToOptions("slotIn", options), {
  immediate: true,
});

useListFilterKeys(prefillFormValues);
</script>

<template>
  <form @submit.prevent="handleSubmit">
    <FormInput
      v-model="form.nameOrSlugCont"
      name="nameOrSlugCont"
      translation-key="filters.equipment.name"
      :no-label="true"
      :clearable="true"
    />

    <BaseSelect
      v-model="form.manufacturerSlugIn"
      name="manufacturer"
      :options="manufacturers ?? []"
      :label="t('labels.filters.manufacturer')"
      :no-label="true"
      multiple
      searchable
    />

    <BaseSelect
      v-model="form.equipmentTypeIn"
      name="equipmentType"
      :options="types ?? []"
      :label="t('labels.filters.equipment.equipmentType')"
      :no-label="true"
      multiple
    />

    <BaseSelect
      v-model="form.itemTypeIn"
      name="itemType"
      :options="itemTypes ?? []"
      :label="t('labels.filters.equipment.itemType')"
      :no-label="true"
      multiple
    />

    <BaseSelect
      v-model="form.subTypeIn"
      name="subType"
      :options="subTypes ?? []"
      :label="t('labels.filters.equipment.subType')"
      :no-label="true"
      multiple
    />

    <BaseSelect
      v-model="form.slotIn"
      name="slot"
      :options="slots ?? []"
      :label="t('labels.filters.equipment.slot')"
      :no-label="true"
      multiple
    />

    <BaseSelect
      v-model="form.sizeIn"
      name="size"
      :options="sizes ?? []"
      :label="t('labels.filters.equipment.size')"
      :no-label="true"
      multiple
    />

    <BaseSelect
      v-model="form.gradeIn"
      name="grade"
      :options="grades ?? []"
      :label="t('labels.filters.equipment.grade')"
      :no-label="true"
      multiple
    />

    <BaseSelect
      v-model="form.weaponClassIn"
      name="weaponClass"
      :options="weaponClasses ?? []"
      :label="t('labels.filters.equipment.weaponClass')"
      :no-label="true"
      multiple
    />

    <br />
    <Btn :disabled="!isFilterSelected" :block="true" @click="resetFilter">
      <i class="fa-light fa-times" />
      {{ t("actions.resetFilter") }}
    </Btn>
  </form>
</template>
