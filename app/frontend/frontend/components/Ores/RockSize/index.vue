<script lang="ts">
export default {
  name: "RockSize",
};
</script>

<script lang="ts" setup>
import { useI18n } from "@/shared/composables/useI18n";
import { useOreFigures } from "@/frontend/composables/useOreFigures";

type Props = {
  scuMin?: number | null;
  scuMax?: number | null;
  massMin?: number | null;
  massMax?: number | null;
};

const props = defineProps<Props>();

const { t } = useI18n();
const { scuRange, massRange } = useOreFigures();

const scu = computed(() => scuRange(props.scuMin, props.scuMax));
const mass = computed(() => massRange(props.massMin, props.massMax));
</script>

<template>
  <span v-if="scu || mass" class="rock-size" data-test="rock-size">
    <span v-if="scu" class="rock-size__figure">
      <span class="rock-size__label">{{ t("labels.ore.yield") }}</span>
      {{ scu }}
    </span>
    <span v-if="mass" class="rock-size__figure">
      <span class="rock-size__label">{{ t("labels.ore.mass") }}</span>
      {{ mass }}
    </span>
  </span>
</template>

<style lang="scss" scoped>
.rock-size {
  display: inline-flex;
  flex-wrap: wrap;
  gap: 2px 12px;
  font-size: 0.75rem;
  font-variant-numeric: tabular-nums;
  color: var(--color-text, #c8c8c8);

  &__figure {
    display: inline-flex;
    align-items: baseline;
    gap: 6px;
  }

  &__label {
    color: var(--color-text-dim, #959595);
  }
}
</style>
