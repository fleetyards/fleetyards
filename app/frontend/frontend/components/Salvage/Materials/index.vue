<script lang="ts">
export default {
  name: "SalvageMaterials",
};
</script>

<script lang="ts" setup>
import Panel from "@/shared/components/base/Panel/index.vue";
import PanelHeading from "@/shared/components/base/Panel/Heading/index.vue";
import PanelBody from "@/shared/components/base/Panel/Body/index.vue";
import { HeadingLevelEnum } from "@/shared/components/base/Heading/types";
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

const sourceLabel = (source: SalvageMaterialSourceEnum) =>
  source === SalvageMaterialSourceEnum.SCRAPING
    ? t("labels.salvageMetrics.materialSources.scraping")
    : t("labels.salvageMetrics.materialSources.disintegration");

const price = (material: ModelSalvageMaterial) =>
  material.price === null
    ? t("labels.salvageMetrics.noBuyer")
    : t("labels.salvageMetrics.pricePerScu", {
        price: toNumber(material.price, "integer"),
      });
</script>

<template>
  <div class="salvage-materials">
    <Panel
      v-for="material in materials"
      :key="`${material.source}-${material.slug}`"
      data-test="salvage-material"
    >
      <PanelHeading :level="HeadingLevelEnum.H3">
        {{ material.name }}
        <template #subtitle>
          {{ sourceLabel(material.source) }}
        </template>
      </PanelHeading>
      <PanelBody>
        <p class="salvage-materials__price" data-test="salvage-material-price">
          {{ price(material) }}
        </p>
        <p
          v-if="material.soldSlug !== material.slug"
          class="salvage-materials__refined"
        >
          {{ t("labels.salvageMetrics.soldAs", { name: material.soldName }) }}
        </p>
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
      </PanelBody>
    </Panel>
  </div>
</template>

<style lang="scss" scoped>
.salvage-materials {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(280px, 1fr));
  gap: 1rem;
}

.salvage-materials__price {
  margin-bottom: 0.25rem;
  font-size: 1.25rem;
  font-weight: 600;
}

.salvage-materials__refined {
  color: color.adjust($text-color, $lightness: -20%);
}

.salvage-materials__actions {
  display: flex;
  flex-wrap: wrap;
  gap: 0.5rem;
  margin-top: 0.75rem;
}
</style>
