<script lang="ts">
export default {
  name: "ModelCrewMetrics",
};
</script>

<script lang="ts" setup>
import type { Model } from "@/services/fyApi";
import MetricsCard from "@/frontend/components/Models/MetricsCard/index.vue";
import CrewPositions from "@/frontend/components/Models/CrewPositions/index.vue";
import { useI18n } from "@/shared/composables/useI18n";

interface Props {
  model: Model;
}

defineProps<Props>();

const { t } = useI18n();
</script>

<template>
  <MetricsCard
    :title="t('labels.model.crewPositions')"
    data-test="model-crew-metrics"
  >
    <CrewPositions :model="model" headless />
  </MetricsCard>
</template>
