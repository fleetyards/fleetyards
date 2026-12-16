<script lang="ts">
export default {
  name: "ShipDetailActions",
};
</script>

<script lang="ts" setup>
import type { ModelExtended } from "@/services/fyApi";
import AddToHangar from "@/frontend/components/Models/AddToHangar/index.vue";
import ShipDetailLoadouts from "@/frontend/components/Models/ShipDetail/Loadouts/index.vue";
import ShareBtn from "@/frontend/components/ShareBtn/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import BtnDropdown from "@/shared/components/base/BtnDropdown/index.vue";
import { BtnSizesEnum } from "@/shared/components/base/Btn/types";
import { useComlink } from "@/shared/composables/useComlink";
import { useI18n } from "@/shared/composables/useI18n";
import starcitizenToolsLogo from "@/images/icons/starcitizentools.svg";

interface Props {
  model: ModelExtended;
  shareTitle?: string;
}

const props = withDefaults(defineProps<Props>(), {
  shareTitle: "",
});

const { t, toDollar, toUEC, currentLocale } = useI18n();

const comlink = useComlink();

// From the route, so a ship opened from another ship's page shares its own.
const route = useRoute();

const shareUrl = computed(() =>
  new URL(route.fullPath, window.location.origin).toString(),
);

const wikiUrl = computed(
  () => `https://starcitizen.tools/${props.model.rsiName}`,
);

// The in-game price at a glance on the button that lists where to buy it; the
// exact figure is in the tooltip. A ship the game does not sell keeps the plain
// availability label, as it may still be rented.
const shortPrice = computed(() => {
  if (!props.model.price) return undefined;

  const amount = new Intl.NumberFormat(currentLocale(), {
    notation: "compact",
    maximumFractionDigits: 1,
  }).format(props.model.price);

  return `${amount} ${t("number.units.uec")}`;
});

const openAvailability = () => {
  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/AvailabilityModal/index.vue"),
    props: {
      soldAt: props.model.availability.soldAt,
      rentalAt: props.model.availability.rentalAt,
    },
  });
};
</script>

<template>
  <div class="ship-actions" data-test="ship-detail-actions">
    <Btn
      v-if="model.onSale && model.pledgePrice && model.links?.storeUrl"
      :href="`${model.links?.storeUrl}#buying-options`"
      class="ship-actions__price"
      data-test="ship-detail-price"
    >
      {{ t("actions.model.onSale", { price: toDollar(model.pledgePrice) }) }}
      <small class="ship-actions__hint">{{ t("labels.taxExcluded") }}</small>
    </Btn>
    <Btn
      v-else
      :href="model.links?.storeUrl"
      class="ship-actions__price"
      data-test="ship-detail-price"
    >
      <template v-if="model.pledgePrice">
        {{ t("labels.base.pricePledge") }}
        {{ toDollar(model.pledgePrice) }}
      </template>
      <template v-else>{{ t("actions.model.store") }}</template>
    </Btn>

    <Btn
      v-tooltip="
        model.price ? { content: toUEC(model.price), html: true } : undefined
      "
      data-test="ship-detail-availability"
      @click="openAvailability"
    >
      <i class="fa-light fa-store" />
      <span v-if="shortPrice" data-test="ship-detail-price-in-game">
        {{ t("labels.shipDetail.buyFor", { price: shortPrice }) }}
      </span>
      <template v-else>{{ t("labels.base.availability") }}</template>
    </Btn>

    <AddToHangar :model="model" :size="BtnSizesEnum.SM" />

    <ShipDetailLoadouts :model="model" />

    <BtnDropdown expand-left data-test="model-dropdown">
      <ShareBtn
        data-test="share"
        :url="shareUrl"
        :title="shareTitle"
        :size="BtnSizesEnum.SM"
      />
      <Btn
        v-if="model.hasImages"
        :to="{ name: 'ship-images', params: { slug: model.slug } }"
      >
        <i class="fa fa-images" />
        <span>{{ t("nav.images") }}</span>
      </Btn>
      <Btn
        v-if="model.hasVideos"
        :to="{ name: 'ship-videos', params: { slug: model.slug } }"
      >
        <i class="fa-light fa-video" />
        <span>{{ t("nav.videos") }}</span>
      </Btn>
      <Btn
        :to="{ name: 'ship-views', params: { slug: model.slug } }"
        data-test="ship-detail-views"
      >
        <i class="fa-light fa-cube" />
        <span>{{ t("nav.shipViews") }}</span>
      </Btn>
      <Btn :to="{ name: 'ship-history', params: { slug: model.slug } }">
        <i class="fa-light fa-clock-rotate-left" />
        <span>{{ t("nav.shipHistory") }}</span>
      </Btn>
      <Btn v-if="model.media.brochure?.url" :href="model.media.brochure.url">
        <i class="fa-light fa-download" />
        <span>{{ t("labels.model.brochure") }}</span>
      </Btn>
      <Btn
        :to="{ name: 'compare', query: { models: [model.slug] } }"
        data-test="compare"
      >
        <i class="fa-light fa-code-compare" />
        <span>{{ t("actions.compare.ships") }}</span>
      </Btn>
      <Btn v-if="model.links?.salesPageUrl" :href="model.links.salesPageUrl">
        <i class="fa-duotone fa-megaphone" />
        <span>{{ t("labels.model.salesPage") }}</span>
      </Btn>
      <Btn :href="wikiUrl">
        <img :src="starcitizenToolsLogo" alt="Starcitizen.tools" />
        <span>{{ t("labels.model.wiki") }}</span>
      </Btn>
    </BtnDropdown>
  </div>
</template>

<style lang="scss" scoped>
// Buttons wrap onto a second line before they shrink: a narrowed button cuts
// its label, a wrapped row keeps every one readable.
.ship-actions {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 8px;
}

.ship-actions__price {
  flex: 1 1 auto;

  @media (min-width: $desktop-breakpoint) {
    flex: 0 0 auto;
  }
}

.ship-actions__hint {
  margin-left: 6px;
  color: var(--color-text-dim);
}
</style>
