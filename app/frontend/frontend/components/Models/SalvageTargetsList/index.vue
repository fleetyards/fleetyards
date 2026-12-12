<script lang="ts">
export default {
  name: "ModelsSalvageTargetsList",
};
</script>

<script lang="ts" setup>
import ModelSection from "@/frontend/components/Models/Section/index.vue";
import AsyncData from "@/shared/components/AsyncData.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { useSalvageLabels } from "@/frontend/composables/useSalvageLabels";
import { useModelSalvageTargets } from "@/services/fyApi";

interface Props {
  modelSlug: string;
}

const props = defineProps<Props>();

const { data, ...asyncStatus } = useModelSalvageTargets(props.modelSlug);

const { t } = useI18n();

const { reachSummary, reachLimits } = useSalvageLabels();

const targets = computed(() => data.value?.targets ?? []);

const isEmpty = computed(
  () =>
    !targets.value.length &&
    (asyncStatus.isSuccess.value || asyncStatus.isError.value),
);
</script>

<template>
  <ModelSection
    v-if="!isEmpty"
    anchor="salvage-reach"
    :model-slug="modelSlug"
    :title="t('labels.salvageMetrics.reachTitle')"
  >
    <AsyncData :async-status="asyncStatus" inline-spinner hide-error>
      <template #resolved>
        <p class="salvage-reach__summary" data-test="salvage-reach-summary">
          {{ reachSummary(targets) }}
          {{
            reachLimits(data?.disintegrationMaxRadius, data?.fractureMaxRadius)
          }}
        </p>
        <Btn
          :to="{ name: 'salvage', query: { salvager: modelSlug } }"
          data-test="salvage-reach-overview"
        >
          {{ t("labels.salvageMetrics.openOverview") }}
        </Btn>
      </template>
    </AsyncData>
  </ModelSection>
</template>

<style lang="scss" scoped>
.salvage-reach__summary {
  color: color.adjust($text-color, $lightness: -20%);
}
</style>
