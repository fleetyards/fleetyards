<script lang="ts">
export default {
  name: "InventoryCargoGrid",
};
</script>

<script lang="ts" setup>
import Loader from "@/shared/components/Loader/index.vue";
import { useCargoCommodities } from "@/frontend/composables/useCargoCommodities";
import { useCargoGridShip } from "@/frontend/composables/useCargoGridShip";
import type { InventoryStockRecord } from "@/frontend/types/logistics";
import { useI18n } from "@/shared/composables/useI18n";
import { drawable, inventoryLoad, stackLabel, stowedGoods } from "./load";

const CargoGridViewer = defineAsyncComponent(
  () => import("@/frontend/components/CargoGridViewer/index.vue"),
);

type Props = {
  records: InventoryStockRecord[];
  loading?: boolean;
  // The ship whose hold the goods are in; without one they stand in stacks.
  shipSlug?: string;
  // The modules fitted to it.
  moduleIds?: string[];
};

const props = withDefaults(defineProps<Props>(), {
  loading: false,
  shipSlug: undefined,
  moduleIds: () => [],
});

const { t } = useI18n();

const {
  loading: shipLoading,
  modulesWithCargo,
  combinedCargoHolds,
  setModuleSlugs,
} = useCargoGridShip(computed(() => props.shipSlug));

watch(
  [modulesWithCargo, () => props.moduleIds],
  ([modules, ids]) => {
    setModuleSlugs(
      modules.filter(({ id }) => ids.includes(id)).map(({ slug }) => slug),
    );
  },
  { immediate: true },
);

const stowed = computed(() =>
  stowedGoods(props.records, t("labels.logistics.grid.gear")),
);

const { sizesOf, waitingFor } = useCargoCommodities(() =>
  stowed.value.goods.map(({ commodity }) => commodity),
);

const waiting = computed(
  () =>
    props.loading ||
    shipLoading.value ||
    stowed.value.goods.some(({ commodity }) => waitingFor(commodity)),
);

const load = computed(() =>
  drawable(
    inventoryLoad(stowed.value.goods, sizesOf, combinedCargoHolds.value),
  ),
);
</script>

<template>
  <div class="inventory-cargo-grid" data-test="inventory-cargo-grid">
    <Loader v-if="waiting" :loading="waiting" />
    <template v-else>
      <CargoGridViewer
        v-if="load.requests.length"
        class="inventory-cargo-grid__viewer"
        :cargo-holds="combinedCargoHolds"
        :container-requests="load.requests"
      />
      <p
        v-else
        class="inventory-cargo-grid__hint"
        data-test="inventory-cargo-grid-empty"
      >
        {{ t("labels.logistics.grid.empty") }}
      </p>

      <ul v-if="stowed.goods.length" class="inventory-cargo-grid__goods">
        <li
          v-for="({ label, scu }, index) in stowed.goods"
          :key="index"
          data-test="inventory-cargo-grid-goods"
        >
          <span
            v-if="!combinedCargoHolds.length"
            class="inventory-cargo-grid__mark"
            >{{ stackLabel(index) }}</span
          >
          {{ label }}
          <strong>{{ t("labels.cargoGridViewer.load.total", { scu }) }}</strong>
        </li>
      </ul>

      <p
        v-if="load.drawnScu < load.totalScu"
        class="inventory-cargo-grid__hint"
        data-test="inventory-cargo-grid-partial"
      >
        {{
          t("labels.logistics.grid.partial", {
            drawn: load.drawnScu,
            total: load.totalScu,
          })
        }}
      </p>
      <p
        v-if="stowed.unmeasured"
        class="inventory-cargo-grid__hint"
        data-test="inventory-cargo-grid-unmeasured"
      >
        {{ t("labels.logistics.unmeasured", { count: stowed.unmeasured }) }}
      </p>
    </template>
  </div>
</template>

<style lang="scss" scoped>
.inventory-cargo-grid {
  position: relative;
  min-height: 300px;

  &__viewer {
    height: max(420px, calc(100dvh - 320px));
  }

  &__goods {
    display: flex;
    flex-wrap: wrap;
    gap: 0.25rem 1.5rem;
    margin: 0;
    padding: 10px 0;
    font-size: 0.85rem;
    list-style: none;
  }

  &__mark {
    display: inline-block;
    min-width: 1.5rem;
    margin-right: 0.25rem;
    padding: 0 0.35rem;
    border: 1px solid var(--border-color);
    border-radius: var(--border-radius);
    font-size: 0.75rem;
    font-weight: 600;
    text-align: center;
  }

  &__hint {
    margin: 0 0 0.5rem;
    color: var(--body-color-secondary);
    font-size: 0.85rem;
  }
}
</style>
