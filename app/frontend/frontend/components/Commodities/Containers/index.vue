<script lang="ts">
export default {
  name: "CommodityContainers",
};
</script>

<script lang="ts" setup>
import MetricsCard from "@/frontend/components/Models/MetricsCard/index.vue";
import { type CommodityContainer } from "@/services/fyApi";
import { useComlink } from "@/shared/composables/useComlink";
import { useI18n } from "@/shared/composables/useI18n";

type Props = {
  containers: CommodityContainer[];
};

defineProps<Props>();

const { t, toQuantity } = useI18n();

const comlink = useComlink();

const openHolo = (container: CommodityContainer) => {
  comlink.emit("open-modal", {
    component: () => import("@/frontend/components/ItemHoloModal/index.vue"),
    fullscreen: true,
    props: { media: container.media },
  });
};

const hasHolo = (container: CommodityContainer) => !!container.media.holo?.url;
</script>

<template>
  <MetricsCard
    v-if="containers.length"
    :title="t('headlines.commodity.containers')"
    variant="slim"
    data-test="commodity-containers"
  >
    <div class="commodity-containers__grid">
      <component
        :is="hasHolo(container) ? 'button' : 'div'"
        v-for="container in containers"
        :key="container.key"
        :type="hasHolo(container) ? 'button' : undefined"
        class="commodity-containers__item"
        :class="{
          'commodity-containers__item--interactive': hasHolo(container),
        }"
        data-test="commodity-container"
        @click="hasHolo(container) && openHolo(container)"
      >
        <img
          class="commodity-containers__image"
          :src="
            container.media.angledView?.mediumUrl ||
            container.media.angledView?.url
          "
          :alt="container.name"
          loading="lazy"
        />
        <span class="commodity-containers__size">
          {{ toQuantity(container.size) }} {{ t("number.units.cargo") }}
        </span>
      </component>
    </div>
  </MetricsCard>
</template>

<style lang="scss" scoped>
@import "index";
</style>
