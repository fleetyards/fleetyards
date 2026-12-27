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

const claimTime = (minutes: number) => {
  const { key, parts } = claimTimeKey(minutes);

  return t(key, parts);
};

const rows = computed(() => {
  const { claimMinutes, expeditedClaimMinutes, expediteFee } =
    props.insurance ?? {};

  return [
    {
      key: "claim-time",
      label: t("labels.insurance.claimTime"),
      value: claimMinutes ? claimTime(claimMinutes) : undefined,
    },
    {
      key: "expedited-time",
      label: t("labels.insurance.expeditedTime"),
      value: expeditedClaimMinutes
        ? claimTime(expeditedClaimMinutes)
        : undefined,
    },
    {
      key: "expedite-fee",
      label: t("labels.insurance.expediteFee"),
      value: expediteFee
        ? `${toNumber(expediteFee, "integer")} ${t("number.units.uec")}`
        : undefined,
    },
  ].filter((row) => row.value !== undefined);
});
</script>

<template>
  <MetricsCard
    v-if="rows.length"
    collapse-key="insurance"
    :title="t('labels.insurance.title')"
    data-test="insurance-metrics"
  >
    <dl class="metrics-card__rows">
      <div v-for="row in rows" :key="row.key" class="metrics-card__row">
        <dt class="metrics-card__row__label">{{ row.label }}</dt>
        <dd class="metrics-card__row__value">{{ row.value }}</dd>
      </div>
    </dl>
  </MetricsCard>
</template>

<style lang="scss" scoped>
@import "@/shared/components/metricsCard";
</style>
