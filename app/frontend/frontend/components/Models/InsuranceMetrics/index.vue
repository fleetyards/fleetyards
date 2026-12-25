<script lang="ts">
export default {
  name: "ModelInsuranceMetrics",
};
</script>

<script lang="ts" setup>
import MetricsCard from "@/frontend/components/Models/MetricsCard/index.vue";
import type { ModelInsurance } from "@/services/fyApi";
import { claimTimeKey } from "@/frontend/utils/claimTime";
import { useI18n } from "@/shared/composables/useI18n";

type Props = {
  insurance?: ModelInsurance;
};

const props = withDefaults(defineProps<Props>(), {
  insurance: undefined,
});

const { t, toNumber } = useI18n();

const hasData = computed(
  () =>
    !!props.insurance?.claimMinutes ||
    !!props.insurance?.expeditedClaimMinutes ||
    !!props.insurance?.expediteFee,
);

const claimTime = (minutes: number) => {
  const { key, parts } = claimTimeKey(minutes);

  return t(key, parts);
};
</script>

<template>
  <MetricsCard
    v-if="hasData"
    collapse-key="insurance"
    :title="t('labels.insurance.title')"
    data-test="insurance-metrics"
  >
    <div class="metrics-card__hero metrics-card__hero--grid">
      <div v-if="insurance?.claimMinutes" class="metrics-card__tile">
        <div class="metrics-card__tile__label">
          {{ t("labels.insurance.claimTime") }}
        </div>
        <div class="metrics-card__tile__value">
          {{ claimTime(insurance.claimMinutes) }}
        </div>
      </div>
      <div v-if="insurance?.expeditedClaimMinutes" class="metrics-card__tile">
        <div class="metrics-card__tile__label">
          {{ t("labels.insurance.expeditedTime") }}
        </div>
        <div class="metrics-card__tile__value">
          {{ claimTime(insurance.expeditedClaimMinutes) }}
        </div>
      </div>
      <div v-if="insurance?.expediteFee" class="metrics-card__tile">
        <div class="metrics-card__tile__label">
          {{ t("labels.insurance.expediteFee") }}
        </div>
        <div class="metrics-card__tile__value">
          {{ toNumber(insurance.expediteFee, "integer") }}
          <span class="metrics-card__tile__unit">
            {{ t("number.units.uec") }}
          </span>
        </div>
      </div>
    </div>
  </MetricsCard>
</template>

<style lang="scss" scoped>
@import "@/shared/components/metricsCard";
</style>
