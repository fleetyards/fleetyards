<script lang="ts" setup>
import AsyncData from "@/shared/components/AsyncData.vue";
import ShipDetailArrival from "@/frontend/components/Models/ShipDetail/Arrival/index.vue";
import {
  endArrival,
  useShipArrival,
} from "@/frontend/composables/useShipArrival";
import { useModel as useModelQuery } from "@/services/fyApi";

const route = useRoute();

const slug = computed(() => route.params.slug as string);

const { data: model, ...asyncStatus } = useModelQuery(slug);

const { arrival, travelling } = useShipArrival();

const arriving = computed(() =>
  route.name === "ship" &&
  arrival.value?.model.slug === slug.value &&
  (travelling.value || asyncStatus.isPending.value)
    ? arrival.value
    : undefined,
);

const openedSlug = slug.value;

onBeforeUnmount(() => endArrival(openedSlug));
</script>

<template>
  <ShipDetailArrival
    v-if="arriving"
    :model="arriving.model"
    :picture="arriving.picture"
  />
  <AsyncData v-else :async-status="asyncStatus">
    <template #resolved>
      <router-view :model="model" />
    </template>
  </AsyncData>
</template>
