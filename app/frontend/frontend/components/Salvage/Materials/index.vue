<script lang="ts">
export default {
  name: "SalvageMaterials",
};
</script>

<script lang="ts" setup>
import Btn from "@/shared/components/base/Btn/index.vue";
import { BtnSizesEnum } from "@/shared/components/base/Btn/types";
import { useI18n } from "@/shared/composables/useI18n";
import {
  type ModelSalvageMaterial,
  SalvageMaterialSourceEnum,
} from "@/services/fyApi";

interface Props {
  materials: ModelSalvageMaterial[];
}

defineProps<Props>();

const { t, toNumber } = useI18n();

const isScraping = (material: ModelSalvageMaterial) =>
  material.source === SalvageMaterialSourceEnum.SCRAPING;

const sourceLabel = (material: ModelSalvageMaterial) =>
  isScraping(material)
    ? t("labels.salvageMetrics.materialSources.scraping")
    : t("labels.salvageMetrics.materialSources.disintegration");

</script>

<template>
  <div class="salvage-materials">
    <div
      v-for="material in materials"
      :key="`${material.source}-${material.slug}`"
      class="salvage-materials__row"
      data-test="salvage-material"
    >
      <i
        class="fa-light salvage-materials__icon"
        :class="isScraping(material) ? 'fa-layer-group' : 'fa-cubes'"
        aria-hidden="true"
      />
      <div class="salvage-materials__name">
        <span class="salvage-materials__title">
          {{ material.name }}
          <span class="salvage-materials__source">
            {{ sourceLabel(material) }}
          </span>
        </span>
        <span
          v-if="material.soldSlug !== material.slug"
          class="salvage-materials__note"
        >
          {{ t("labels.salvageMetrics.soldAs", { name: material.soldName }) }}
        </span>
      </div>
      <div class="salvage-materials__price" data-test="salvage-material-price">
        <span v-if="material.price !== null" class="salvage-materials__amount">
          {{
            t("labels.salvageMetrics.pricePerScu", {
              price: toNumber(material.price, "integer"),
            })
          }}
        </span>
        <span v-else class="salvage-materials__note">
          {{ t("labels.salvageMetrics.noBuyer") }}
        </span>
      </div>
      <div class="salvage-materials__actions">
        <Btn
          :to="{ name: 'commodity', params: { slug: material.soldSlug } }"
          :size="BtnSizesEnum.SM"
          data-test="salvage-material-sell"
        >
          {{ t("labels.salvageMetrics.whereToSell") }}
        </Btn>
        <Btn
          :to="{
            name: 'trade-routes',
            query: { commodity: material.soldSlug },
          }"
          :size="BtnSizesEnum.SM"
          data-test="salvage-material-routes"
        >
          {{ t("labels.salvageMetrics.tradeRoutes") }}
        </Btn>
      </div>
    </div>
  </div>
</template>

<style lang="scss" scoped>
.salvage-materials {
  display: flex;
  flex-direction: column;
  gap: var(--list-row-gap, 8px);
}

.salvage-materials__row {
  display: grid;
  grid-template-columns: 32px minmax(0, 1fr) auto auto;
  align-items: center;
  gap: 16px;
  padding: 14px 18px;
  background: var(--color-control, rgb(39 43 48 / 0.9));
  border: 1px solid var(--color-edge-soft, rgb(122 130 136 / 0.28));
  border-radius: var(--radius-surface-slim, 12px);
}

.salvage-materials__icon {
  font-size: 22px;
  text-align: center;
  color: var(--color-muted, #7a8288);
}

.salvage-materials__name,
.salvage-materials__price {
  display: flex;
  flex-direction: column;
  gap: 2px;
}

.salvage-materials__price {
  align-items: flex-end;
}

.salvage-materials__title {
  font-weight: 600;
  color: var(--color-lifted, #eee);
}

.salvage-materials__source {
  font-weight: 400;
  color: var(--color-text-dim, #959595);
}

.salvage-materials__note {
  font-size: 13px;
  color: var(--color-text-dim, #959595);
}

.salvage-materials__amount {
  font-size: 18px;
  font-weight: 600;
  color: var(--color-lifted, #eee);
  white-space: nowrap;
}

.salvage-materials__actions {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
}

@media (max-width: 768px) {
  .salvage-materials__row {
    grid-template-columns: 32px minmax(0, 1fr) auto;
  }

  .salvage-materials__actions {
    grid-column: 2 / -1;
  }
}
</style>
