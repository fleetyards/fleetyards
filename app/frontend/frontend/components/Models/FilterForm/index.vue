<script lang="ts">
export default {
  name: "ModelsFilterForm",
};
</script>

<script lang="ts" setup>
import { useListFilterKeys } from "@/shared/components/FilteredList/filterKeys";
import FilterGroup from "@/shared/components/FilterGroup/index.vue";
import { hasActiveFilters } from "@/shared/utils/Filters";
import RadioList from "@/shared/components/base/RadioList/index.vue";
import BaseSelect from "@/shared/components/base/Select/index.vue";
import ManufacturerSelect from "@/frontend/components/base/ManufacturerSelect/index.vue";
import ProductionStatusSelect from "@/frontend/components/base/ProductionStatusSelect/index.vue";
import ClassificationSelect from "@/frontend/components/base/ModelClassificationSelect/index.vue";
import FocusSelect from "@/frontend/components/base/ModelFocusSelect/index.vue";
import SizeSelect from "@/frontend/components/base/ModelSizeSelect/index.vue";
import WillItFitSelect from "@/frontend/components/base/ModelWillItFitSelect/index.vue";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import FormToggle from "@/shared/components/base/FormToggle/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { useFilterOptions } from "@/shared/composables/useFilterOptions";
import { useLandingServiceIcons } from "@/frontend/composables/useLandingServiceIcons";
import { type ModelQuery } from "@/services/fyApi";
import { useModelFilters } from "@/frontend/composables/useModelFilters";
import { InputTypesEnum } from "@/shared/components/base/FormInput/types";

const { t } = useI18n();

const prefillFormValues = () => {
  return {
    searchCont: filters.value.searchCont,
    nameCont: filters.value.nameCont,
    onSaleEq: filters.value.onSaleEq,
    ingameOnlyEq: filters.value.ingameOnlyEq,
    priceLteq: filters.value.priceLteq,
    priceGteq: filters.value.priceGteq,
    pledgePriceLteq: filters.value.pledgePriceLteq,
    pledgePriceGteq: filters.value.pledgePriceGteq,
    cargoGteq: filters.value.cargoGteq,
    cargoLteq: filters.value.cargoLteq,
    lengthLteq: filters.value.lengthLteq,
    lengthGteq: filters.value.lengthGteq,
    beamLteq: filters.value.beamLteq,
    beamGteq: filters.value.beamGteq,
    heightLteq: filters.value.heightLteq,
    heightGteq: filters.value.heightGteq,
    willItFit: filters.value.willItFit,
    manufacturerIn: filters.value.manufacturerIn || [],
    classificationIn: filters.value.classificationIn || [],
    focusIn: filters.value.focusIn || [],
    stealthEq: filters.value.stealthEq,
    withLandingServices: filters.value.withLandingServices || [],
    productionStatusIn: filters.value.productionStatusIn || [],
    priceIn: filters.value.priceIn || [],
    pledgePriceIn: filters.value.pledgePriceIn || [],
    sizeIn: filters.value.sizeIn || [],
    withCargo: filters.value.withCargo,
  };
};

const setupForm = () => {
  form.value = prefillFormValues();
};

const { filter, resetFilter, isFilterSelected, filters } =
  useModelFilters(setupForm);

const handleSubmit = () => {
  filter(form.value);
};

const form = ref<ModelQuery>(prefillFormValues());

watch(
  () => form.value,
  () => {
    filter(form.value);
  },
  { deep: true },
);

const { booleanOptions, priceOptions, pledgePriceOptions } = useFilterOptions();

const { options: landingServiceOptions } = useLandingServiceIcons();
const hasGroupFilters = (keys: string[]) =>
  hasActiveFilters(filters.value, keys);

useListFilterKeys(prefillFormValues);
</script>

<template>
  <form @submit.prevent="handleSubmit">
    <FilterGroup
      :label="t('filteredList.groups.ship')"
      :active="
        hasGroupFilters([
          'nameCont',
          'manufacturerIn',
          'productionStatusIn',
          'classificationIn',
          'focusIn',
          'stealthEq',
          'withLandingServices',
          'sizeIn',
          'ingameOnlyEq',
        ])
      "
      default-open
    >
      <FormInput
        v-model="form.nameCont"
        name="model-name"
        translation-key="filters.models.name"
        :no-label="true"
        :clearable="true"
      />

      <ManufacturerSelect v-model="form.manufacturerIn" name="manufacturer" />

      <ProductionStatusSelect
        v-model="form.productionStatusIn"
        name="production-status"
      />

      <ClassificationSelect
        v-model="form.classificationIn"
        name="classification"
      />

      <FocusSelect v-model="form.focusIn" name="focus" />

      <RadioList
        v-model="form.stealthEq"
        :label="t('labels.filters.models.stealth')"
        :reset-label="t('labels.all')"
        :options="booleanOptions"
        name="stealth"
      />

      <BaseSelect
        v-model="form.withLandingServices"
        :options="landingServiceOptions"
        unsorted
        :label="t('labels.filters.models.withLandingServices')"
        name="landing-services"
        :multiple="true"
        :no-label="true"
      />

      <SizeSelect v-model="form.sizeIn" name="size" />

      <RadioList
        v-model="form.ingameOnlyEq"
        :label="t('labels.filters.models.ingameOnly')"
        :reset-label="t('labels.all')"
        :options="booleanOptions"
        name="ingame-only"
      />
    </FilterGroup>

    <FilterGroup
      :label="t('filteredList.groups.capacity')"
      :active="
        hasGroupFilters([
          'willItFit',
          'cargoGteq',
          'cargoLteq',
          'lengthGteq',
          'lengthLteq',
          'beamGteq',
          'beamLteq',
          'heightGteq',
          'heightLteq',
          'withCargo',
        ])
      "
    >
      <WillItFitSelect v-model="form.willItFit" name="will-it-fit" />

      <div class="row">
        <div class="col-6">
          <FormInput
            v-model="form.cargoGteq"
            name="model-cargo-gteq"
            type="number"
            :min="0"
            translation-key="filters.models.cargoGt"
            :no-placeholder="true"
          />
        </div>
        <div class="col-6">
          <FormInput
            v-model="form.cargoLteq"
            name="model-cargo-lteq"
            type="number"
            :min="0"
            translation-key="filters.models.cargoLt"
            :no-placeholder="true"
          />
        </div>
      </div>

      <div class="row">
        <div class="col-6">
          <FormInput
            v-model="form.lengthGteq"
            name="model-length-gteq"
            :type="InputTypesEnum.NUMBER"
            translation-key="filters.models.lengthGt"
            :no-placeholder="true"
          />
        </div>

        <div class="col-6">
          <FormInput
            v-model="form.lengthLteq"
            name="model-length-lteq"
            :type="InputTypesEnum.NUMBER"
            translation-key="filters.models.lengthLt"
            :no-placeholder="true"
          />
        </div>
      </div>

      <div class="row">
        <div class="col-6">
          <FormInput
            v-model="form.beamGteq"
            name="model-beam-gteq"
            :type="InputTypesEnum.NUMBER"
            translation-key="filters.models.beamGt"
            :no-placeholder="true"
          />
        </div>

        <div class="col-6">
          <FormInput
            v-model="form.beamLteq"
            name="model-beam-lteq"
            :type="InputTypesEnum.NUMBER"
            translation-key="filters.models.beamLt"
            :no-placeholder="true"
          />
        </div>
      </div>

      <div class="row">
        <div class="col-6">
          <FormInput
            v-model="form.heightGteq"
            name="model-height-gteq"
            :type="InputTypesEnum.NUMBER"
            translation-key="filters.models.heightGt"
            :no-placeholder="true"
          />
        </div>

        <div class="col-6">
          <FormInput
            v-model="form.heightLteq"
            name="model-height-lteq"
            :type="InputTypesEnum.NUMBER"
            translation-key="filters.models.heightLt"
            :no-placeholder="true"
          />
        </div>
      </div>

      <FormToggle
        v-model="form.withCargo"
        :label="t('labels.filters.models.withCargo')"
        name="withCargo"
      />
    </FilterGroup>

    <FilterGroup
      :label="t('filteredList.groups.price')"
      :active="
        hasGroupFilters([
          'pledgePriceIn',
          'priceIn',
          'pledgePriceGteq',
          'pledgePriceLteq',
          'priceGteq',
          'priceLteq',
          'onSaleEq',
        ])
      "
    >
      <BaseSelect
        v-model="form.pledgePriceIn"
        :options="pledgePriceOptions"
        :label="t('labels.filters.models.pledgePrice')"
        name="pledge-price"
        :multiple="true"
        :no-label="true"
      />

      <BaseSelect
        v-model="form.priceIn"
        :options="priceOptions"
        :label="t('labels.filters.models.price')"
        name="price"
        :multiple="true"
        :no-label="true"
      />

      <div class="row">
        <div class="col-6">
          <FormInput
            v-model="form.pledgePriceGteq"
            name="model-pledge-price-gteq"
            :type="InputTypesEnum.NUMBER"
            translation-key="filters.models.pledgePriceGt"
            :no-placeholder="true"
          />
        </div>
        <div class="col-6">
          <FormInput
            v-model="form.pledgePriceLteq"
            name="model-pledge-price-lteq"
            :type="InputTypesEnum.NUMBER"
            translation-key="filters.models.pledgePriceLt"
            :no-placeholder="true"
          />
        </div>
      </div>

      <div class="row">
        <div class="col-6">
          <FormInput
            v-model="form.priceGteq"
            name="model-price-gteq"
            :type="InputTypesEnum.NUMBER"
            translation-key="filters.models.priceGt"
            :no-placeholder="true"
          />
        </div>
        <div class="col-6">
          <FormInput
            v-model="form.priceLteq"
            name="model-price-lteq"
            :type="InputTypesEnum.NUMBER"
            translation-key="filters.models.priceLt"
            :no-placeholder="true"
          />
        </div>
      </div>

      <RadioList
        v-model="form.onSaleEq"
        :label="t('labels.filters.models.onSale')"
        :reset-label="t('labels.all')"
        :options="booleanOptions"
        name="sale"
      />
    </FilterGroup>
    <Btn :disabled="!isFilterSelected" :block="true" @click="resetFilter">
      <i class="fa-light fa-times" />
      {{ t("actions.resetFilter") }}
    </Btn>
  </form>
</template>
