<script lang="ts">
export default {
  name: "HangarInventoryDetailPage",
};
</script>

<script lang="ts" setup>
import PageActions from "@/shared/components/PageActions/index.vue";
import LocationName from "@/frontend/components/LocationName/index.vue";
import { useInventoryUpdates } from "@/frontend/composables/useInventoryUpdates";
import AsyncData from "@/shared/components/AsyncData.vue";
import BreadCrumbs from "@/shared/components/BreadCrumbs/index.vue";
import { type Crumb } from "@/shared/components/BreadCrumbs/types";
import Heading from "@/shared/components/base/Heading/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import BtnGroup from "@/shared/components/base/BtnGroup/index.vue";
import FilteredList from "@/shared/components/FilteredList/index.vue";
import { BtnSizesEnum, BtnTonesEnum } from "@/shared/components/base/Btn/types";
import {
  type HangarInventoryItem,
  useHangarInventory,
  useHangarInventoryItems,
  useHangarInventoryStock,
  useDestroyHangarInventoryItem,
  useArrangeHangarInventoryStock,
} from "@/services/fyApi";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import InventoryItemFilterForm from "@/frontend/components/Logistics/InventoryItemFilterForm/index.vue";
import InventoryCargoGrid from "@/frontend/components/Logistics/InventoryCargoGrid/index.vue";
import type { PinnedPlacement } from "@/frontend/components/CargoGridViewer/arrangement";
import InventoryLedgerTables from "@/frontend/components/Logistics/InventoryLedgerTables/index.vue";
import { useInventoryItemFilters } from "@/frontend/composables/useInventoryItemFilters";
import { useInventoryStockList } from "@/frontend/composables/useInventoryStockList";
import type {
  InventoryStockRecord,
  InventoryTarget,
} from "@/frontend/types/logistics";
import { useLedgerTab } from "@/frontend/composables/useLedgerTab";
import { useI18n } from "@/shared/composables/useI18n";
import { useComlink } from "@/shared/composables/useComlink";
import { useTransferModal } from "@/frontend/composables/useTransferModal";
import { AppConfirmTonesEnum } from "@/shared/components/AppConfirm/types";

const { t } = useI18n();
const route = useRoute();
const router = useRouter();
const comlink = useComlink();
const { displaySuccess, displayAlert, displayConfirm } = useAppNotifications();

const inventorySlug = computed(() => route.params.inventory as string);

const { activeTab } = useLedgerTab(["grid"]);

const {
  data: inventory,
  refetch: refetchInventory,
  ...asyncInventoryStatus
} = useHangarInventory(inventorySlug);

const {
  data: stockData,
  isLoading: stockLoading,
  refetch: refetchStock,
} = useHangarInventoryStock(inventorySlug);

const { stockRecords } = useInventoryStockList(stockData);

const refetchAll = async () => {
  await refetchLogItems();
};

const { getQuery, isFilterSelected } = useInventoryItemFilters(refetchAll);

// Only this store's pings: one subscription carries every inventory the
// reader holds, and a deposit into another one is not this page's business.
useInventoryUpdates(
  () => {
    void refetchInventory();
    void refetchStock();
    void refetchLogItems();
  },
  // The slug alone is not an address: it is unique within its holder, not
  // across holders, so a fleet store named "Refinery" would match the
  // reader's own one.
  {
    filter: (change) =>
      change.fleetSlug === undefined &&
      change.inventorySlug === inventorySlug.value,
  },
);

const queryParams = computed(() => ({
  q: getQuery(),
}));

const {
  data: items,
  refetch: refetchLogItems,
  ...logAsyncStatus
} = useHangarInventoryItems(inventorySlug, queryParams);

const logLoading = logAsyncStatus.isLoading;

const itemsList = computed<HangarInventoryItem[]>(
  () => items.value?.items ?? [],
);

const activeRecords = computed<(HangarInventoryItem | InventoryStockRecord)[]>(
  () => (activeTab.value === "log" ? itemsList.value : stockRecords.value),
);

const refetch = async () => {
  await refetchLogItems();
  await refetchStock();
};

const stockItemRoute = (slug?: string) => ({
  name: "hangar-inventory-item",
  params: { inventory: inventorySlug.value, item: slug },
});

const destroyMutation = useDestroyHangarInventoryItem();

const arrangeMutation = useArrangeHangarInventoryStock();

const arrange = async (placements: PinnedPlacement[]) => {
  try {
    await arrangeMutation.mutateAsync({
      hangarInventorySlug: inventorySlug.value,
      data: { placements },
    });
  } catch {
    displayAlert({ text: t("messages.logistics.arrange.failure") });
  }

  await refetchStock();
};

const destroyEntry = (entry: HangarInventoryItem) => {
  displayConfirm({
    tone: AppConfirmTonesEnum.DANGER,
    text: t("messages.logistics.inventoryItem.destroy.confirm"),
    onConfirm: async () => {
      try {
        await destroyMutation.mutateAsync({
          hangarInventorySlug: inventorySlug.value,
          id: entry.id,
        });

        displaySuccess({
          text: t("messages.logistics.inventoryItem.destroy.success"),
        });

        await refetch();
      } catch {
        displayAlert({
          text: t("messages.logistics.inventoryItem.destroy.failure"),
        });
      }
    },
  });
};

const modalTarget = computed<InventoryTarget>(() => ({
  kind: "hangar",
  slug: inventorySlug.value,
}));

const openItemModal = (initialEntryType: "deposit" | "withdrawal") => {
  if (!inventory.value) return;

  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/Logistics/InventoryItemModal/index.vue"),
    props: {
      target: modalTarget.value,
      initialEntryType,
    },
  });
};

const { openTransferModal, openTransferForSelection } = useTransferModal({
  source: () => inventory.value,
  records: () => stockRecords.value,
  onSent: () =>
    Promise.all([refetchStock(), refetchLogItems(), refetchInventory()]),
});
const openCsvImportModal = () => {
  if (!inventory.value) return;

  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/Logistics/CsvImportModal/index.vue"),
    props: { target: modalTarget.value },
  });
};

const openEditModal = () => {
  if (!inventory.value) return;

  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/Hangar/Logistics/InventoryModal/index.vue"),
    props: { inventory: inventory.value },
  });
};

// The emitter is global, so each listener goes with the page.
const unbinds: (() => void)[] = [];

onMounted(() => {
  unbinds.push(
    comlink.on("inventory-item-created", () => void refetch()),
    comlink.on("hangar-inventory-updated", () => void refetchInventory()),
    comlink.on("hangar-inventory-deleted", (slug) => {
      if (slug !== inventorySlug.value) return;

      void router.push({ name: "hangar-inventories" });
    }),
  );
});

onUnmounted(() => unbinds.forEach((unbind) => unbind()));

const crumbs = computed<Crumb[]>(() => [
  {
    to: { name: "hangar" },
    label: t("nav.hangar.index"),
  },
  {
    to: { name: "hangar-inventories" },
    label: t("nav.hangar.inventories"),
  },
]);
</script>

<template>
  <BreadCrumbs :crumbs="crumbs" />

  <AsyncData :async-status="asyncInventoryStatus">
    <template #resolved>
      <template v-if="inventory">
        <Heading size="hero" hero inline-sub-heading>
          <template #default>
            {{ inventory.name }}
          </template>
          <template v-if="inventory.location" #subHeading>
            <LocationName
              :text="inventory.location"
              :linked="inventory.linkedLocation"
            />
          </template>
        </Heading>
        <p v-if="inventory.description" class="text-muted">
          {{ inventory.description }}
        </p>

        <PageActions v-slot="{ menu }">
          <Btn data-test="inventory-deposit" @click="openItemModal('deposit')">
            <i class="fa-duotone fa-arrow-down-to-square" />
            {{ t("actions.logistics.deposit") }}
          </Btn>
          <Btn @click="openItemModal('withdrawal')">
            <i class="fa-duotone fa-arrow-up-from-square" />
            {{ t("actions.logistics.withdraw") }}
          </Btn>
          <Btn @click="openCsvImportModal">
            <i class="fa-duotone fa-file-csv" />
            {{ t("actions.logistics.importCsv") }}
          </Btn>
          <Btn
            :aria-label="t('actions.logistics.editInventory')"
            data-test="inventory-edit"
            @click="openEditModal"
          >
            <i class="fa-duotone fa-pen" />
            <template v-if="menu">
              {{ t("actions.logistics.editInventory") }}
            </template>
          </Btn>
        </PageActions>

        <!-- `placeholders`, so both views draw their own wait. The two tables
             take a loading flag already and hold themselves open with a header and
             a page of placeholder rows; the log view was the one that never got
             the chance, since only the stock view turns the frame's spinner off. -->
        <FilteredList
          name="hangar-inventory-items"
          :records="activeRecords"
          :async-status="logAsyncStatus"
          :hide-loading="activeTab !== 'log'"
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
                :active="activeTab === 'grid'"
                mobile-icon-only
                data-test="inventory-grid-view"
                @click="activeTab = 'grid'"
              >
                <i class="fa-duotone fa-cube" />
                {{ t("labels.logistics.gridView") }}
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
            <InventoryCargoGrid
              v-if="activeTab === 'grid'"
              :records="stockRecords"
              :loading="stockLoading"
              :capacity-scu="inventory?.capacityScu"
              :dimensions="inventory?.dimensions"
              arrangeable
              @arrange="arrange"
            />
            <InventoryLedgerTables
              v-else
              :active-tab="activeTab"
              :stock-records="stockRecords"
              :log-records="itemsList"
              :stock-loading="stockLoading"
              :log-loading="logLoading"
              stock-selectable
              show-notes
            >
              <template #stock-actions="{ record }">
                <Btn
                  :size="BtnSizesEnum.SM"
                  :aria-label="t('actions.logistics.transfer')"
                  :title="t('actions.logistics.transfer')"
                  :data-test="`stock-transfer-${record.slug}`"
                  @click="openTransferModal([record as InventoryStockRecord])"
                >
                  <i class="fa-duotone fa-right-left" />
                </Btn>
              </template>
              <template #stock-selected-actions="{ selected }">
                <Btn
                  :size="BtnSizesEnum.SM"
                  data-test="stock-transfer-selected"
                  @click="openTransferForSelection(selected)"
                >
                  <i class="fa-duotone fa-right-left" />
                  {{ t("actions.logistics.transfer") }}
                </Btn>
              </template>
              <template #stock-name="{ record }">
                <router-link :to="stockItemRoute(record.slug)">
                  {{ record.name }}
                </router-link>
              </template>
              <template #log-name="{ record }">
                <router-link :to="stockItemRoute(record.stockSlug)">
                  {{ record.name }}
                </router-link>
              </template>
              <template #log-actions="{ record }">
                <Btn
                  :size="BtnSizesEnum.SM"
                  :tone="BtnTonesEnum.DANGER"
                  :aria-label="t('actions.logistics.destroyEntry')"
                  :title="t('actions.logistics.destroyEntry')"
                  @click="destroyEntry(record as HangarInventoryItem)"
                >
                  <i class="fa-duotone fa-trash" />
                </Btn>
              </template>
            </InventoryLedgerTables>
          </template>
        </FilteredList>
      </template>
    </template>
  </AsyncData>
</template>
