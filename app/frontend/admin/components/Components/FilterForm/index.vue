<script lang="ts">
export default {
  name: "ComponentsFilterForm",
};
</script>

<script lang="ts" setup>
import {
  InputSizesEnum,
  InputTypesEnum,
} from "@/shared/components/base/FormInput/types";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import RadioList from "@/shared/components/base/RadioList/index.vue";
import ManufacturerSelect from "@/admin/components/base/ManufacturerSelect/index.vue";
import ComponentCategorySelect from "@/admin/components/base/ComponentCategorySelect/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { useFilterOptions } from "@/shared/composables/useFilterOptions";
import { type ComponentQuery } from "@/services/fyAdminApi";
import { useComponentFilters } from "@/admin/composables/useComponentFilters";

const { t } = useI18n();

const { booleanOptions } = useFilterOptions();

// The API answers from the current build unless told otherwise, so the reset
// choice is that build and the one option is the way out of it.
const buildOptions = computed(() => [
  { label: t("labels.filters.components.allBuilds"), value: "false" },
]);

const prefillFormValues = () => {
  return {
    nameCont: filters.value.nameCont,
    storeImageBlank: filters.value.storeImageBlank,
    currentVersion: filters.value.currentVersion,
    categoryIn: filters.value.categoryIn || [],
    manufacturerIdIn: filters.value.manufacturerIdIn || [],
    buyPriceGteq: filters.value.buyPriceGteq,
    buyPriceLteq: filters.value.buyPriceLteq,
    sellPriceGteq: filters.value.sellPriceGteq,
    sellPriceLteq: filters.value.sellPriceLteq,
  };
};

const setupForm = () => {
  form.value = prefillFormValues();
};

const { filter, resetFilter, isFilterSelected, filters } =
  useComponentFilters(setupForm);

const handleSubmit = () => {
  filter(form.value);
};

const form = ref<ComponentQuery>(prefillFormValues());

watch(
  () => form.value,
  () => {
    filter(form.value);
  },
  { deep: true },
);
</script>

<template>
  <form @submit.prevent="handleSubmit">
    <Teleport to="#header-left">
      <FormInput
        :size="InputSizesEnum.MEDIUM"
        v-model="form.nameCont"
        name="search"
        translation-key="filters.components.name"
        :no-label="true"
        :clearable="true"
        inline
      />
    </Teleport>

    <ManufacturerSelect
      v-model="form.manufacturerIdIn"
      value-attr="id"
      name="manufacturer"
    />

    <ComponentCategorySelect v-model="form.categoryIn" name="category" />

    <RadioList
      v-model="form.currentVersion"
      :label="t('labels.filters.components.build')"
      :reset-label="t('labels.filters.components.currentBuild')"
      :options="buildOptions"
      name="currentVersion"
    />

    <RadioList
      v-model="form.storeImageBlank"
      :label="t('labels.filters.components.storeImageBlank')"
      :reset-label="t('labels.all')"
      :options="booleanOptions"
      name="storeImageBlank"
    />

    <div class="row">
      <div class="col-6">
        <FormInput
          v-model="form.buyPriceGteq"
          name="component-buy-price-gteq"
          :type="InputTypesEnum.NUMBER"
          translation-key="filters.components.buyPriceGt"
          :no-placeholder="true"
        />
      </div>
      <div class="col-6">
        <FormInput
          v-model="form.buyPriceLteq"
          name="component-buy-price-lteq"
          :type="InputTypesEnum.NUMBER"
          translation-key="filters.components.buyPriceLt"
          :no-placeholder="true"
        />
      </div>
    </div>

    <div class="row">
      <div class="col-6">
        <FormInput
          v-model="form.sellPriceGteq"
          name="component-sell-price-gteq"
          :type="InputTypesEnum.NUMBER"
          translation-key="filters.components.sellPriceGt"
          :no-placeholder="true"
        />
      </div>
      <div class="col-6">
        <FormInput
          v-model="form.sellPriceLteq"
          name="component-sell-price-lteq"
          :type="InputTypesEnum.NUMBER"
          translation-key="filters.components.sellPriceLt"
          :no-placeholder="true"
        />
      </div>
    </div>

    <br />
    <Btn :disabled="!isFilterSelected" :block="true" @click="resetFilter">
      <i class="fa-light fa-times" />
      {{ t("actions.resetFilter") }}
    </Btn>
  </form>
</template>
