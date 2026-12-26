<script lang="ts">
export default {
  name: "ListedLoadoutsFilterForm",
};
</script>

<script lang="ts" setup>
import { useListFilterKeys } from "@/shared/components/FilteredList/filterKeys";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import ModelPickerSelect from "@/frontend/components/Models/PickerSelect/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { useListedLoadoutFilters } from "@/frontend/composables/useListedLoadoutFilters";
import {
  type ListedLoadoutQuery,
  type ModelQuery,
  ModelProductionStatusEnum,
} from "@/services/fyApi";

const { t } = useI18n();

const prefillFormValues = (): ListedLoadoutQuery => ({
  nameCont: filters.value.nameCont,
  modelSlugEq: filters.value.modelSlugEq,
});

const setupForm = () => {
  form.value = prefillFormValues();
};

const { filter, resetFilter, isFilterSelected, filters } =
  useListedLoadoutFilters(setupForm);

const form = ref<ListedLoadoutQuery>(prefillFormValues());

watch(
  () => form.value,
  () => filter(form.value),
  { deep: true },
);

// Only a flight-ready ship has loadouts.
const flightReady: ModelQuery = {
  productionStatusIn: [ModelProductionStatusEnum.FLIGHT_READY],
};

useListFilterKeys(prefillFormValues);
</script>

<template>
  <form @submit.prevent="filter(form)">
    <FormInput
      v-model="form.nameCont"
      name="loadout-name"
      translation-key="filters.loadouts.name"
      :no-label="true"
      :clearable="true"
    />

    <ModelPickerSelect
      v-model="form.modelSlugEq"
      name="ship"
      :label="t('labels.filters.loadouts.ship')"
      :query="flightReady"
    />

    <br />
    <Btn :disabled="!isFilterSelected" :block="true" @click="resetFilter">
      <i class="fa-light fa-times" />
      {{ t("actions.resetFilter") }}
    </Btn>
  </form>
</template>
