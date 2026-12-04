<script lang="ts">
export default {
  name: "HangarGameState",
};
</script>

<script lang="ts" setup>
import { useHangarGameState } from "@/services/fyApi";
import { useI18n } from "@/shared/composables/useI18n";

const { t, toUEC, l } = useI18n();

// Only the owner's own hangar page renders this, and the overlay is what
// fills it: a player who never synced sees nothing.
const { data: gameState } = useHangarGameState();

const contract = computed(() => gameState.value?.contract);

const contractProgress = computed(() => {
  const { objectivesCompleted, objectivesTotal } = contract.value || {};

  if (objectivesTotal === null || objectivesTotal === undefined) {
    return undefined;
  }

  return `${objectivesCompleted ?? 0}/${objectivesTotal}`;
});
</script>

<template>
  <div
    v-if="gameState?.uecBalance !== null && gameState?.uecBalance !== undefined"
    v-tooltip="
      gameState.uecBalanceAt
        ? l(gameState.uecBalanceAt, 'datetime.formats.default')
        : undefined
    "
    class="metrics-item"
    data-test="hangar-game-wallet"
  >
    <div class="metrics-label">{{ t("labels.hangarMetrics.uecBalance") }}:</div>
    <div class="metrics-value">
      <!-- eslint-disable-next-line vue/no-v-html -->
      <span v-html="toUEC(gameState.uecBalance)" />
    </div>
  </div>
  <div
    v-if="contract?.title"
    v-tooltip="contract.currentObjective || contract.giverName || undefined"
    class="metrics-item"
    data-test="hangar-game-contract"
  >
    <div class="metrics-label">
      {{ t("labels.hangarMetrics.trackedContract") }}:
    </div>
    <div class="metrics-value">
      {{ contract.title }}
      <span v-if="contractProgress" class="hangar-game-state__progress">
        {{ contractProgress }}
      </span>
    </div>
  </div>
</template>

<style lang="scss" scoped>
.hangar-game-state__progress {
  margin-left: 4px;
  color: var(--color-text-dim);
}
</style>
