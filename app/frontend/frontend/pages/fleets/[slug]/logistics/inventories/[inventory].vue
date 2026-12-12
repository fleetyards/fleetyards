<script lang="ts">
export default {
  name: "FleetLogisticsInventoryDetailPage",
};
</script>

<script lang="ts" setup>
import PageActions from "@/shared/components/PageActions/index.vue";
import LocationName from "@/frontend/components/LocationName/index.vue";
import { useInventoryUpdates } from "@/frontend/composables/useInventoryUpdates";
import { BtnSizesEnum, BtnTonesEnum } from "@/shared/components/base/Btn/types";
import AsyncData from "@/shared/components/AsyncData.vue";
import BreadCrumbs from "@/shared/components/BreadCrumbs/index.vue";
import { type Crumb } from "@/shared/components/BreadCrumbs/types";
import Heading from "@/shared/components/base/Heading/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import BtnGroup from "@/shared/components/base/BtnGroup/index.vue";
import FilteredList from "@/shared/components/FilteredList/index.vue";
import {
  type Fleet,
  type FleetMember,
  type FleetInventoryItem,
  getFleetInventoriesQueryKey,
  useFleetInventory,
  useFleetInventoryItems,
  useFleetInventoryStock,
  useDestroyFleetInventory,
  useDestroyFleetInventoryItem,
  useArrangeFleetInventoryStock,
} from "@/services/fyApi";
import { useInventoryDestroy } from "@/frontend/composables/useInventoryDestroy";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import MemberName from "@/frontend/components/Fleets/MemberName/index.vue";
import InventoryItemFilterForm from "@/frontend/components/Logistics/InventoryItemFilterForm/index.vue";
import InventoryCargoGrid from "@/frontend/components/Logistics/InventoryCargoGrid/index.vue";
import type { PinnedPlacement } from "@/frontend/components/CargoGridViewer/arrangement";
import InventoryLedgerTables from "@/frontend/components/Logistics/InventoryLedgerTables/index.vue";
import { useInventoryItemFilters } from "@/frontend/composables/useInventoryItemFilters";
import { useInventoryStockList } from "@/frontend/composables/useInventoryStockList";
import type { InventoryStockRecord } from "@/frontend/types/logistics";
import { useLedgerTab } from "@/frontend/composables/useLedgerTab";
import { useI18n } from "@/shared/composables/useI18n";
import { useComlink } from "@/shared/composables/useComlink";
import { useTransferModal } from "@/frontend/composables/useTransferModal";
import { AppConfirmTonesEnum } from "@/shared/components/AppConfirm/types";

type Props = {
  fleet: Fleet;
  membership: FleetMember;
};

const props = defineProps<Props>();

const { t } = useI18n();
const route = useRoute();
const router = useRouter();
const comlink = useComlink();

const fleetSlug = computed(() => props.fleet.slug);
const inventorySlug = computed(() => route.params.inventory as string);

const { activeTab } = useLedgerTab(["grid"]);

const {
  data: inventory,
  refetch: refetchInventory,
  ...asyncInventoryStatus
} = useFleetInventory(fleetSlug, inventorySlug);

// Only what the reader carries, to hold the list against their own cargo.
const heldByMe = ref(false);

// Stock view (aggregated)
const {
  data: stockData,
  isLoading: stockLoading,
  refetch: refetchStock,
} = useFleetInventoryStock(
  fleetSlug,
  inventorySlug,
  computed(() => (heldByMe.value ? { heldByMe: true } : {})),
);

const { stockRecords } = useInventoryStockList(stockData);

const refetchAll = async () => {
  await refetchLogItems();
};

const { getQuery, isFilterSelected } = useInventoryItemFilters(refetchAll);

// Both halves of the address: a slug is unique within its fleet, not across
// them, so two fleets can each hold a "Refinery".
useInventoryUpdates(
  () => {
    void refetchInventory();
    void refetchStock();
    void refetchLogItems();
  },
  {
    filter: (change) =>
      change.fleetSlug === fleetSlug.value &&
      change.inventorySlug === inventorySlug.value,
  },
);

const queryParams = computed(() => ({
  q: getQuery(),
}));

// Log view (raw entries)
const {
  data: items,
  refetch: refetchLogItems,
  ...logAsyncStatus
} = useFleetInventoryItems(fleetSlug, inventorySlug, queryParams);

const logLoading = logAsyncStatus.isLoading;

const refetch = async () => {
  await refetchLogItems();
  await refetchStock();
};

const itemsList = computed<FleetInventoryItem[]>(
  () => items.value?.items ?? [],
);

const activeRecords = computed<(FleetInventoryItem | InventoryStockRecord)[]>(
  () => (activeTab.value === "log" ? itemsList.value : stockRecords.value),
);

const canManageInventory = computed(
  () => props.membership?.capabilities?.updateInventories ?? false,
);

const { openTransferModal, openTransferForSelection } = useTransferModal({
  source: () => inventory.value,
  records: () => stockRecords.value,
  fleetSlug: () => fleetSlug.value,
  onSent: () => Promise.all([refetchStock(), refetchAll(), refetchInventory()]),
});

const { displaySuccess, displayAlert, displayConfirm } = useAppNotifications();

const stockItemRoute = (slug?: string) => ({
  name: "fleet-logistics-inventory-item",
  params: {
    slug: props.fleet.slug,
    inventory: inventorySlug.value,
    item: slug,
  },
});

const destroyMutation = useDestroyFleetInventoryItem();

// A layout saved from part of the stock would drop every other crate's
// place, so only the whole of it is arranged.
const canArrange = computed(() => canManageInventory.value && !heldByMe.value);

const arrangeMutation = useArrangeFleetInventoryStock();

const arrange = async (placements: PinnedPlacement[]) => {
  try {
    await arrangeMutation.mutateAsync({
      fleetSlug: fleetSlug.value,
      fleetInventorySlug: inventorySlug.value,
      data: { placements },
    });
  } catch {
    displayAlert({ text: t("messages.logistics.arrange.failure") });
  }

  await refetchStock();
};

const destroyEntry = (entry: FleetInventoryItem) => {
  displayConfirm({
    tone: AppConfirmTonesEnum.DANGER,
    text: t("messages.logistics.inventoryItem.destroy.confirm"),
    onConfirm: async () => {
      try {
        await destroyMutation.mutateAsync({
          fleetSlug: props.fleet.slug,
          fleetInventorySlug: inventorySlug.value,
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

const openDepositModal = () => {
  if (!inventory.value) return;

  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/Fleets/Logistics/InventoryItemModal/index.vue"),
    props: {
      fleet: props.fleet,
      inventory: inventory.value,
      initialEntryType: "deposit",
    },
  });
};

const openWithdrawModal = () => {
  if (!inventory.value) return;

  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/Fleets/Logistics/InventoryItemModal/index.vue"),
    props: {
      fleet: props.fleet,
      inventory: inventory.value,
      initialEntryType: "withdrawal",
    },
  });
};

const openHandoverModal = (lot: InventoryStockRecord) => {
  if (!inventory.value) return;

  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/Fleets/Logistics/HandoverModal/index.vue"),
    props: {
      fleet: props.fleet,
      inventory: inventory.value,
      lot,
    },
  });
};

const openCsvImportModal = () => {
  if (!inventory.value) return;

  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/Logistics/CsvImportModal/index.vue"),
    props: {
      target: {
        kind: "fleet",
        fleetSlug: props.fleet.slug,
        slug: inventory.value.slug,
      },
    },
  });
};

const openEditModal = () => {
  if (!inventory.value) return;

  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/Fleets/Logistics/InventoryModal/index.vue"),
    props: {
      fleet: props.fleet,
      inventory: inventory.value,
      deletable: props.membership?.capabilities?.destroyInventories ?? false,
    },
  });
};

const leaveDeleted = () =>
  void router.push({
    name: "fleet-logistics",
    params: { slug: props.fleet.slug },
  });

// A role may grant deleting inventories without editing them, and the edit
// modal is where a member who may do both finds the delete.
const canOnlyDestroyInventory = computed(
  () =>
    !canManageInventory.value &&
    (props.membership?.capabilities?.destroyInventories ?? false),
);

const destroyInventoryMutation = useDestroyFleetInventory();

const { deleting, destroyInventory } = useInventoryDestroy({
  inventory: () => inventory.value,
  destroy: () =>
    destroyInventoryMutation.mutateAsync({
      fleetSlug: fleetSlug.value,
      slug: inventorySlug.value,
    }),
  listKey: () => getFleetInventoriesQueryKey(fleetSlug.value),
  onDeleted: leaveDeleted,
});

// The emitter is global, so each listener goes with the page.
const unbinds: (() => void)[] = [];

onMounted(() => {
  unbinds.push(
    comlink.on("fleet-inventory-item-created", () => void refetch()),
    comlink.on("fleet-inventory-updated", () => void refetchInventory()),
    comlink.on("fleet-inventory-deleted", (slug) => {
      if (slug !== inventorySlug.value) return;

      leaveDeleted();
    }),
  );
});

onUnmounted(() => unbinds.forEach((unbind) => unbind()));

const crumbs = computed<Crumb[]>(() => [
  {
    to: { name: "fleet", params: { slug: props.fleet.slug } },
    label: props.fleet.name,
  },
  {
    to: { name: "fleet-logistics", params: { slug: props.fleet.slug } },
    label: t("nav.fleets.logistics.index"),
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
        <p v-if="inventory.manager" class="inventory-detail-manager">
          {{ t("labels.logistics.managedBy") }}
          <MemberName :member="inventory.manager as unknown as FleetMember" />
        </p>
        <p v-if="inventory.description" class="text-muted">
          {{ inventory.description }}
        </p>
        <PageActions v-if="canOnlyDestroyInventory" v-slot="{ menu }">
          <Btn
            :tone="BtnTonesEnum.DANGER"
            :confirm="t('messages.logistics.inventory.destroy.confirm')"
            :loading="deleting"
            :aria-label="t('actions.delete')"
            data-test="inventory-destroy"
            @click="destroyInventory"
          >
            <i class="fa-duotone fa-trash" />
            <template v-if="menu">
              {{ t("actions.delete") }}
            </template>
          </Btn>
        </PageActions>
        <PageActions v-else-if="canManageInventory" v-slot="{ menu }">
          <Btn @click="openDepositModal">
            <i class="fa-duotone fa-arrow-down-to-square" />
            {{ t("actions.logistics.deposit") }}
          </Btn>
          <Btn @click="openWithdrawModal">
            <i class="fa-duotone fa-arrow-up-from-square" />
            {{ t("actions.logistics.withdraw") }}
          </Btn>
          <Btn @click="openCsvImportModal">
            <i class="fa-duotone fa-file-csv" />
            {{ t("actions.logistics.importCsv") }}
          </Btn>
          <Btn
            :aria-label="t('actions.logistics.editInventory')"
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
          name="inventory-items"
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
            <Btn
              v-if="activeTab !== 'log'"
              :active="heldByMe"
              mobile-icon-only
              data-test="stock-held-by-me"
              @click="heldByMe = !heldByMe"
            >
              <i class="fa-duotone fa-user" />
              {{ t("labels.logistics.heldByMe") }}
            </Btn>
          </template>

          <template #default>
            <InventoryCargoGrid
              v-if="activeTab === 'grid'"
              :records="stockRecords"
              :loading="stockLoading"
              :capacity-scu="inventory?.capacityScu"
              :dimensions="inventory?.dimensions"
              :arrangeable="canArrange"
              @arrange="arrange"
            />
            <InventoryLedgerTables
              v-else
              :active-tab="activeTab"
              :stock-records="stockRecords"
              :log-records="itemsList"
              :stock-loading="stockLoading"
              :log-loading="logLoading"
              show-member
              show-holders
              show-added-by
              show-notes
              :stock-selectable="canManageInventory"
            >
              <template v-if="canManageInventory" #stock-actions="{ record }">
                <Btn
                  v-if="(record as InventoryStockRecord).holders?.length"
                  :size="BtnSizesEnum.SM"
                  :aria-label="t('actions.logistics.handover')"
                  :title="t('actions.logistics.handover')"
                  :data-test="`stock-handover-${record.slug}`"
                  @click="openHandoverModal(record as InventoryStockRecord)"
                >
                  <i class="fa-duotone fa-hand-holding-box" />
                </Btn>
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
              <template
                v-if="canManageInventory"
                #stock-selected-actions="{ selected }"
              >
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
              <template v-if="canManageInventory" #log-actions="{ record }">
                <Btn
                  :size="BtnSizesEnum.SM"
                  :tone="BtnTonesEnum.DANGER"
                  :aria-label="t('actions.logistics.destroyEntry')"
                  :title="t('actions.logistics.destroyEntry')"
                  @click="destroyEntry(record as FleetInventoryItem)"
                >
                  <i class="fa-duotone fa-trash" />
                </Btn>
              </template>
              <template #member="{ record }">
                <MemberName
                  v-if="(record as FleetInventoryItem).member"
                  :member="
                    (record as FleetInventoryItem)
                      .member as unknown as FleetMember
                  "
                />
              </template>
              <template #holder="{ record }">
                <MemberName
                  v-if="(record as FleetInventoryItem).holder"
                  :member="
                    (record as FleetInventoryItem)
                      .holder as unknown as FleetMember
                  "
                />
                <span v-else class="text-muted">
                  {{ t("labels.logistics.unassigned") }}
                </span>
              </template>
              <template #addedBy="{ record }">
                <MemberName
                  v-if="(record as FleetInventoryItem).addedBy"
                  :member="
                    (record as FleetInventoryItem)
                      .addedBy as unknown as FleetMember
                  "
                />
              </template>
            </InventoryLedgerTables>
          </template>
        </FilteredList>
      </template>
    </template>
  </AsyncData>
</template>

<style lang="scss" scoped>
.inventory-detail-manager {
  white-space: nowrap;
}
</style>
