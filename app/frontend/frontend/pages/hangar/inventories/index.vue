<script lang="ts">
export default {
  name: "HangarInventoriesPage",
};
</script>

<script lang="ts" setup>
import PageActions from "@/shared/components/PageActions/index.vue";
import { useInventoryUpdates } from "@/frontend/composables/useInventoryUpdates";
import BreadCrumbs from "@/shared/components/BreadCrumbs/index.vue";
import Heading from "@/shared/components/base/Heading/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import BtnGroup from "@/shared/components/base/BtnGroup/index.vue";
import Grid from "@/shared/components/base/Grid/index.vue";
import Loader from "@/shared/components/Loader/index.vue";
import GridSkeleton from "@/shared/components/GridSkeleton/index.vue";
import { useOwnListGeometry } from "@/shared/composables/useOwnListGeometry";
import Empty from "@/shared/components/Empty/index.vue";
import FilteredList from "@/shared/components/FilteredList/index.vue";
import InventoryPanel from "@/frontend/components/Logistics/InventoryPanel/index.vue";
import InventoryItemFilterForm from "@/frontend/components/Logistics/InventoryItemFilterForm/index.vue";
import InventoryLedgerTables from "@/frontend/components/Logistics/InventoryLedgerTables/index.vue";
import {
  type HangarInventory,
  type HangarInventoryItem,
  useHangarInventories,
  useHangarAllInventoryStock,
  useHangarAllInventoryItems,
} from "@/services/fyApi";
import { useInventoryItemFilters } from "@/frontend/composables/useInventoryItemFilters";
import { useInventoryStockList } from "@/frontend/composables/useInventoryStockList";
import type { InventoryStockRecord } from "@/frontend/types/logistics";
import { useLedgerTab } from "@/frontend/composables/useLedgerTab";
import { useI18n } from "@/shared/composables/useI18n";
import { useComlink } from "@/shared/composables/useComlink";
import { useVehicleRoute } from "@/frontend/composables/useVehicleRoute";
import { inventoryStockCsv } from "@/frontend/utils/inventoryStockCsv";
import { downloadCsv } from "@/shared/utils/downloadCsv";
import { format } from "date-fns";

const { t } = useI18n();
const comlink = useComlink();

const { activeTab } = useLedgerTab();

const {
  data: inventories,
  isLoading: inventoriesLoading,
  refetch: refetchInventories,
} = useHangarInventories();

const inventoryList = computed<HangarInventory[]>(
  () => inventories.value?.items ?? [],
);

// This page is the grid's frame: nothing wraps it, so the count its
// placeholders reserve and the height they take are the page's own to keep.
const { count: inventoryCount } = useOwnListGeometry(
  "hangar-inventories",
  inventoryList,
  inventoriesLoading,
);

const refetchAll = async () => {
  await refetchItems();
};

const { getQuery, isFilterSelected } = useInventoryItemFilters(refetchAll);

// Somebody else can move stock through these while the page is open -- a
// transfer accepted into one of them, or another session of the reader's own.
// The grid and the ledger both read it, so both catch up.
useInventoryUpdates(
  () => {
    void refetchInventories();
    void refetchStock();
    void refetchItems();
  },
  // One subscription carries the reader's fleets as well as their own
  // inventories, and a fleet's store is not on this page.
  { filter: (change) => change.fleetSlug === undefined },
);

const queryParams = computed(() => ({
  q: getQuery(),
}));

const {
  data: stockData,
  isLoading: stockLoading,
  refetch: refetchStock,
} = useHangarAllInventoryStock();

const { stockRecords } = useInventoryStockList(stockData);

// Everything in stock, whatever the list below is filtered to.
const exportStock = () => {
  if (!stockData.value?.length) {
    return;
  }

  downloadCsv(
    `fleetyards-inventory-${format(new Date(), "yyyy-MM-dd")}.csv`,
    inventoryStockCsv(stockData.value),
  );
};

const {
  data: allItems,
  refetch: refetchItems,
  ...logAsyncStatus
} = useHangarAllInventoryItems(queryParams);

const logLoading = logAsyncStatus.isLoading;

const itemsList = computed<HangarInventoryItem[]>(
  () => allItems.value?.items ?? [],
);

const activeRecords = computed<(HangarInventoryItem | InventoryStockRecord)[]>(
  () => (activeTab.value === "stock" ? stockRecords.value : itemsList.value),
);

// Every row of the merged stock and log views is grouped per inventory, so it
// carries the inventory it came from and can point at that inventory's item.
const stockItemRoute = (inventorySlug?: string, itemSlug?: string) => ({
  name: "hangar-inventory-item",
  params: { inventory: inventorySlug, item: itemSlug },
});

const toVehicle = useVehicleRoute();

// A ship inventory shares its slug with every other ship of that model, so it is
// reached through the ship rather than through /hangar/inventories/:slug.
const inventoryRoute = (inventory: HangarInventory) =>
  inventory.vehicle
    ? toVehicle("hangar-vehicle-cargo", inventory.vehicle)
    : { name: "hangar-inventory", params: { inventory: inventory.slug } };

const openInventoryModal = (inventory?: HangarInventory) => {
  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/Hangar/Logistics/InventoryModal/index.vue"),
    props: { inventory },
  });
};

const refetchEverything = async () => {
  await refetchInventories();
  await refetchStock();
  await refetchItems();
};

const unbinds: (() => void)[] = [];

onMounted(() => {
  unbinds.push(
    comlink.on("hangar-inventory-created", () => void refetchEverything()),
    comlink.on("hangar-inventory-updated", () => void refetchEverything()),
    comlink.on("hangar-inventory-deleted", () => void refetchEverything()),
    comlink.on("inventory-item-created", () => void refetchEverything()),
  );
});

onUnmounted(() => unbinds.forEach((unbind) => unbind()));
</script>

<template>
  <BreadCrumbs
    :crumbs="[{ to: { name: 'hangar' }, label: t('nav.hangar.index') }]"
  />
  <Heading size="hero" hero>
    {{ t("headlines.logistics.hangarInventories") }}
  </Heading>

  <PageActions>
    <Btn :to="{ name: 'hangar-transfers' }" data-test="hangar-transfers-link">
      <i class="fa-duotone fa-right-left" />
      {{ t("nav.hangar.transfers") }}
    </Btn>
    <Btn
      :disabled="!stockData?.length"
      data-test="hangar-inventory-export"
      @click="exportStock"
    >
      <i class="fa-duotone fa-file-csv" />
      {{ t("actions.exportAllCsv") }}
    </Btn>
    <Btn data-test="hangar-inventory-create" @click="openInventoryModal()">
      <i class="fa-light fa-plus" />
      {{ t("actions.logistics.createInventory") }}
    </Btn>
  </PageActions>

  <Loader :loading="inventoriesLoading" />

  <Grid v-if="inventoryList.length" :records="inventoryList" primary-key="id">
    <template #default="{ record }">
      <InventoryPanel
        :inventory="record"
        :to="inventoryRoute(record)"
        :editable="!record.vehicle"
        @edit="openInventoryModal(record)"
      />
    </template>
  </Grid>

  <!-- The cards this grid is about to hold, as many of them as it held last
       time: a grid that answers with a spinner in the space it will fill grows
       the page under the reader the moment the answer lands. -->
  <GridSkeleton
    v-else-if="inventoriesLoading"
    variant="summary"
    :count="inventoryCount"
  />

  <Empty
    v-if="!inventoriesLoading && !inventoryList.length"
    variant="box"
    hide-actions
    name="inventories"
  />

  <!-- `placeholders`, so both views draw their own wait. The two tables
       take a loading flag already and hold themselves open with a header and
       a page of placeholder rows; the log view was the one that never got
       the chance, since only the stock view turns the frame's spinner off. -->
  <FilteredList
    v-if="inventoryList.length"
    name="hangar-inventory-items"
    :records="activeRecords"
    :async-status="logAsyncStatus"
    :hide-loading="activeTab === 'stock'"
    :hide-empty="true"
    placeholders
    :is-filter-selected="isFilterSelected"
  >
    <template #filter>
      <InventoryItemFilterForm :update-callback="refetchAll" />
    </template>

    <template #actions-left>
      <BtnGroup segmented>
        <Btn
          :active="activeTab === 'stock'"
          mobile-icon-only
          @click="activeTab = 'stock'"
        >
          <i class="fa-duotone fa-boxes-stacked" />
          {{ t("labels.logistics.stockView") }}
        </Btn>
        <Btn
          :active="activeTab === 'log'"
          mobile-icon-only
          @click="activeTab = 'log'"
        >
          <i class="fa-duotone fa-clock-rotate-left" />
          {{ t("labels.logistics.logView") }}
        </Btn>
      </BtnGroup>
    </template>

    <template #default>
      <InventoryLedgerTables
        :active-tab="activeTab"
        :stock-records="stockRecords"
        :log-records="itemsList"
        :stock-loading="stockLoading"
        :log-loading="logLoading"
        show-inventory
      >
        <template #stock-name="{ record }">
          <router-link
            v-if="record.inventory?.slug && record.slug"
            :to="stockItemRoute(record.inventory.slug, record.slug)"
          >
            {{ record.name }}
          </router-link>
          <template v-else>{{ record.name }}</template>
        </template>
        <template #log-name="{ record }">
          <router-link
            v-if="record.inventory?.slug && record.stockSlug"
            :to="stockItemRoute(record.inventory.slug, record.stockSlug)"
          >
            {{ record.name }}
          </router-link>
          <template v-else>{{ record.name }}</template>
        </template>
      </InventoryLedgerTables>
    </template>
  </FilteredList>
</template>
