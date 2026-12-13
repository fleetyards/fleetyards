<script lang="ts">
export default {
  name: "InventoryCargoGrid",
};
</script>

<script lang="ts" setup>
import Loader from "@/shared/components/Loader/index.vue";
import { useCargoCommodities } from "@/frontend/composables/useCargoCommodities";
import { useCargoItems } from "@/frontend/composables/useCargoItems";
import { useCargoGridShip } from "@/frontend/composables/useCargoGridShip";
import type { InventoryStockRecord } from "@/frontend/types/logistics";
import { useI18n } from "@/shared/composables/useI18n";
import { useLowPowerDevice } from "@/shared/composables/useLowPowerDevice";
import { goodsColor } from "@/frontend/components/CargoGridViewer/constants";
import {
  capacityUse,
  drawable,
  inventoryLoad,
  roomHold,
  stackLabel,
  stockItems,
  stowedGoods,
} from "./load";
import type { PinnedPlacement } from "@/frontend/components/CargoGridViewer/arrangement";
import type { InventoryStockLayoutInput } from "@/services/fyApi";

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
  // What an inventory not in a ship says it holds, and the room it is kept in,
  // in metres, which its goods are packed into like a hold.
  capacityScu?: number | null;
  dimensions?: { x: number; y: number; z: number } | null;
  // Stores where the player stood the crates and resolves once the records
  // show it; without it they cannot be moved by hand.
  save?: (layout: InventoryStockLayoutInput) => Promise<unknown>;
};

const props = withDefaults(defineProps<Props>(), {
  loading: false,
  shipSlug: undefined,
  moduleIds: () => [],
  capacityScu: undefined,
  dimensions: undefined,
  save: undefined,
});

const { t } = useI18n();

// Only a weak device draws the goods as plain boxes in their colours.
const lowPower = useLowPowerDevice();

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

const holds = computed(() => {
  if (props.shipSlug) return combinedCargoHolds.value;

  const room = roomHold(props.dimensions);

  return room ? [room] : [];
});

const items = computed(() => stockItems(props.records));

const { itemOf, waitingForItem } = useCargoItems(items);

const stowed = computed(() =>
  stowedGoods(props.records, t("labels.logistics.grid.gear"), itemOf),
);

const { sizesOf, waitingFor } = useCargoCommodities(() =>
  stowed.value.goods.map(({ commodity }) => commodity),
);

const waiting = computed(
  () =>
    props.loading ||
    shipLoading.value ||
    items.value.some(waitingForItem) ||
    stowed.value.goods.some(({ commodity }) => waitingFor(commodity)),
);

const load = computed(() =>
  drawable(inventoryLoad(stowed.value.goods, sizesOf, holds.value)),
);

// Where the containers are drawn as themselves, a colour would mark a plain
// box no legend explains.
const requests = computed(() =>
  lowPower.value
    ? load.value.requests
    : load.value.requests.map((request) => ({ ...request, color: undefined })),
);

// Every lot of a position carries the position's placements, so each is
// read once.
const stored = computed(() => {
  const seen = new Set<string>();

  return props.records.flatMap((record): PinnedPlacement[] => {
    if (seen.has(record.id)) return [];
    seen.add(record.id);

    return (record.placements ?? []).map((placement) => ({
      ...placement,
      positionId: record.id,
    }));
  });
});

// What the player just did, shown until the save settles and the stock comes
// back with it, or without it where the save failed.
const pending = ref<PinnedPlacement[]>();

const placements = computed(() => pending.value ?? stored.value);

const arrange = async (next: PinnedPlacement[]) => {
  if (!props.save) return;

  pending.value = next;
  try {
    await props.save({
      positionIds: [...new Set(props.records.map(({ id }) => id))],
      placements: next,
    });
  } catch {
    // The page tells the player why; the view goes back to what is stored.
  } finally {
    pending.value = undefined;
  }
};

const use = computed(() =>
  !props.shipSlug && props.capacityScu
    ? capacityUse(stowed.value.goods, props.capacityScu)
    : undefined,
);
</script>

<template>
  <div class="inventory-cargo-grid" data-test="inventory-cargo-grid">
    <Loader v-if="waiting" :loading="waiting" />
    <template v-else>
      <div
        v-if="use"
        class="inventory-cargo-grid__use"
        :class="{ 'inventory-cargo-grid__use--over': use.over }"
        data-test="inventory-cargo-grid-use"
      >
        <div class="inventory-cargo-grid__meter">
          <span :style="{ width: `${use.share * 100}%` }" />
        </div>
        <span>
          {{
            t("labels.logistics.grid.used", {
              used: use.used,
              capacity: capacityScu,
            })
          }}
        </span>
        <strong v-if="use.over">
          {{ t("labels.logistics.grid.over", { over: use.over }) }}
        </strong>
      </div>
      <CargoGridViewer
        v-if="requests.length"
        class="inventory-cargo-grid__viewer"
        :cargo-holds="holds"
        :container-requests="requests"
        :placements="placements"
        :arrangeable="!!save"
        @arrange="arrange"
      >
        <template #details>
          <ul v-if="stowed.goods.length" class="inventory-cargo-grid__goods">
            <li
              v-for="({ label, scu }, index) in stowed.goods"
              :key="index"
              data-test="inventory-cargo-grid-goods"
            >
              <span
                v-if="!holds.length"
                class="inventory-cargo-grid__mark"
                :class="{ 'inventory-cargo-grid__mark--colored': lowPower }"
                :style="lowPower ? { backgroundColor: goodsColor(index) } : {}"
                >{{ stackLabel(index) }}</span
              >
              <span
                v-else-if="lowPower"
                class="inventory-cargo-grid__swatch"
                :style="{ backgroundColor: goodsColor(index) }"
              />
              <span class="inventory-cargo-grid__label">{{ label }}</span>
              <strong>{{
                t("labels.cargoGridViewer.load.total", { scu })
              }}</strong>
            </li>
          </ul>
        </template>
      </CargoGridViewer>
      <p
        v-else
        class="inventory-cargo-grid__hint"
        data-test="inventory-cargo-grid-empty"
      >
        {{ t("labels.logistics.grid.empty") }}
      </p>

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
    @media (width > $desktop-breakpoint) {
      height: max(420px, calc(100dvh - 320px));
    }
  }

  &__use {
    display: flex;
    flex-wrap: wrap;
    align-items: center;
    gap: 0.25rem 0.75rem;
    margin-bottom: 0.5rem;
    font-size: 0.85rem;

    &--over strong {
      color: var(--color-danger);
    }
  }

  &__meter {
    flex: 1 1 8rem;
    max-width: 16rem;
    height: 6px;
    overflow: hidden;
    border-radius: 3px;
    background: var(--color-gray-darker);

    span {
      display: block;
      height: 100%;
      background: var(--color-primary);
    }
  }

  &__use--over &__meter span {
    background: var(--color-danger);
  }

  &__goods {
    display: flex;
    flex-wrap: wrap;
    gap: 0.25rem 1.5rem;
    margin: 0;
    padding: 0;
    font-size: 0.85rem;
    list-style: none;

    @media (max-width: $desktop-breakpoint) {
      display: grid;
      grid-template-columns: repeat(2, minmax(0, 1fr));
      gap: 0.3rem 1.25rem;

      li {
        display: flex;
        align-items: center;
        gap: 0.4rem;
      }

      strong {
        margin-left: auto;
        white-space: nowrap;
      }
    }
  }

  &__label {
    min-width: 0;
    overflow-wrap: anywhere;
    hyphens: auto;

    @media (width > $desktop-breakpoint) {
      margin-right: 0.3em;
    }
  }

  &__swatch {
    display: inline-block;
    flex-shrink: 0;
    width: 0.75rem;
    height: 0.75rem;
    margin-right: 0.35rem;
    border-radius: 2px;
    vertical-align: middle;

    @media (max-width: $desktop-breakpoint) {
      margin-right: 0;
    }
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

    &--colored {
      border-color: transparent;
      color: var(--color-gray-black);
    }
  }

  &__hint {
    margin: 0 0 0.5rem;
    color: var(--body-color-secondary);
    font-size: 0.85rem;
  }
}
</style>
