<script lang="ts">
export default {
  name: "LoadoutPaint",
};
</script>

<script lang="ts" setup>
import { useI18n } from "@/shared/composables/useI18n";
import type { LoadoutPaint } from "@/services/fyApi";

type Props = {
  paint: LoadoutPaint;
};

const props = defineProps<Props>();

const { t } = useI18n();

const image = computed(
  () => props.paint.storeImage?.smallUrl || props.paint.storeImage?.url,
);
</script>

<template>
  <span class="loadout-paint" data-test="loadout-paint">
    <img
      v-if="image"
      :src="image"
      alt=""
      class="loadout-paint__image"
      loading="lazy"
    />
    <i v-else class="fa-duotone fa-paint-roller" aria-hidden="true" />
    <span class="sr-only">{{
      t("labels.vehicle.modelPaintSelect.label")
    }}</span>
    <span class="loadout-paint__name">{{ paint.name }}</span>
  </span>
</template>

<style lang="scss" scoped>
.loadout-paint {
  display: inline-flex;
  align-items: center;
  gap: 8px;
  min-width: 0;
  color: var(--color-text-dim);
  font-size: 0.8125rem;

  &__image {
    flex: none;
    width: 40px;
    height: 24px;
    border-radius: 4px;
    object-fit: cover;
  }

  &__name {
    overflow-wrap: anywhere;
  }
}
</style>
