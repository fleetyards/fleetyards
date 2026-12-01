<script lang="ts">
export default {
  name: "FleetSlotRequiredAwards",
};
</script>

<script lang="ts" setup>
import AwardMark from "@/frontend/components/Fleets/Awards/AwardMark/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { useFleetAwards } from "@/services/fyApi";

type Props = {
  fleetSlug: string;
  awardIds: string[];
};

const props = defineProps<Props>();

const { t } = useI18n();

const { data } = useFleetAwards(() => props.fleetSlug, {
  query: { enabled: () => props.awardIds.length > 0 },
});

const required = computed(() =>
  (data.value?.items ?? []).filter((award) =>
    props.awardIds.includes(award.id),
  ),
);
</script>

<template>
  <span
    v-if="required.length"
    class="slot-required-awards"
    data-test="slot-required-awards"
  >
    <AwardMark
      v-for="award in required"
      :key="award.id"
      v-tooltip="t('fleetAwards.labels.requires', { name: award.name })"
      :award="award"
    />
  </span>
</template>

<style lang="scss" scoped>
.slot-required-awards {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  font-size: 0.9em;
  color: var(--color-text-dim);
}
</style>
