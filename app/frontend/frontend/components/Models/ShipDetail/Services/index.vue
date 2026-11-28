<script lang="ts">
export default {
  name: "ShipDetailServices",
};
</script>

<script lang="ts" setup>
import type { Model } from "@/services/fyApi";
import MetricsCard from "@/frontend/components/Models/MetricsCard/index.vue";
import LandingServiceIcons from "@/shared/components/LandingServiceIcons/index.vue";
import { useLandingServiceIcons } from "@/frontend/composables/useLandingServiceIcons";
import {
  servicingAreaLabel,
  servicingAreaSize,
} from "@/shared/utils/LandingServices";
import { useI18n } from "@/shared/composables/useI18n";

type Props = {
  model: Model;
};

const props = defineProps<Props>();

const { t, toNumber, toUEC } = useI18n();

const { iconsFor } = useLandingServiceIcons();

const landingServices = computed(() => iconsFor(props.model.landingServices));

const servicingAreas = computed(() => props.model.servicingAreas ?? []);

const hasContent = computed(
  () =>
    landingServices.value.length > 0 ||
    !!props.model.price ||
    !!props.model.lastUpdatedAt,
);
</script>

<template>
  <MetricsCard
    v-if="hasContent"
    :title="t('labels.shipDetail.services')"
    class="ship-services"
    data-test="ship-detail-services"
  >
    <template v-if="landingServices.length">
      <div class="metrics-card__section-label">
        {{ t("model.landingServices") }}
      </div>
      <div class="ship-services__icons" data-test="model-landing-services">
        <LandingServiceIcons :services="landingServices" with-labels />
      </div>
      <div
        v-if="servicingAreas.length"
        class="metrics-card__rows"
        data-test="model-servicing-areas"
      >
        <div
          v-for="(area, index) in servicingAreas"
          :key="area.key"
          class="metrics-card__row"
        >
          <span class="metrics-card__row__label">
            {{ servicingAreaLabel(area, index + 1, { t }) }}
          </span>
          <span class="metrics-card__row__value">
            {{ servicingAreaSize(area, { toNumber }) }}
          </span>
        </div>
      </div>
    </template>

    <div v-if="model.price" class="metrics-card__rows">
      <div class="metrics-card__row">
        <span class="metrics-card__row__label">
          {{ t("labels.base.priceInGame") }}
        </span>
        <!-- eslint-disable vue/no-v-html -->
        <span
          v-tooltip="{ content: toUEC(model.price), html: true }"
          class="metrics-card__row__value"
          v-html="toUEC(model.price)"
        />
        <!-- eslint-enable vue/no-v-html -->
      </div>
    </div>

    <div v-if="model.lastUpdatedAt" class="metrics-card__footer">
      <span class="ship-services__updated">
        <span class="ship-services__updated-label">
          {{ t("model.lastUpdatedAt") }}
        </span>
        {{ model.lastUpdatedAtLabel }}
      </span>
    </div>
  </MetricsCard>
</template>

<style lang="scss" scoped>
@import "@/shared/components/metricsCard";

.ship-services__icons {
  margin-bottom: 12px;
  --landing-service-icon-size: 24px;
}

.ship-services__updated {
  font-size: 0.8125rem;
  color: $text-color;
  font-variant-numeric: tabular-nums;

  &-label {
    color: $gray-light;
  }
}
</style>
