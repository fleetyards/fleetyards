<script lang="ts">
export default {
  name: "ShipDetailArrival",
};
</script>

<script lang="ts" setup>
import type { Model } from "@/services/fyApi";
import ShipDetailHeader from "../Header/index.vue";
import { SHIP_PICTURE } from "@/frontend/composables/useShipArrival";

interface Props {
  model: Model;
  picture: string;
}

defineProps<Props>();
</script>

<template>
  <div class="ship-detail" data-test="ship-detail-arrival">
    <div class="ship-detail__hero">
      <div class="ship-detail__stage" :data-arrival="SHIP_PICTURE">
        <img :src="picture" alt="" class="ship-detail__visual" />
      </div>
    </div>
    <div class="ship-detail__rail">
      <div class="ship-detail__side">
        <ShipDetailHeader :model="model" class="ship-detail__header" />
      </div>
    </div>
  </div>
</template>

<style lang="scss" scoped>
@import "../index";

.ship-detail__visual {
  object-fit: cover;
}
</style>
