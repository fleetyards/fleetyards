<script lang="ts">
export default {
  name: "HangarVehicleCargoPage",
};
</script>

<script lang="ts" setup>
import MetricsCard from "@/frontend/components/Models/MetricsCard/index.vue";
import VehicleTabLayout from "@/frontend/components/Vehicles/TabLayout/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import BtnGroup from "@/shared/components/base/BtnGroup/index.vue";
import BtnDropdown from "@/shared/components/base/BtnDropdown/index.vue";
import FilteredList from "@/shared/components/FilteredList/index.vue";
import { BtnSizesEnum, BtnTonesEnum } from "@/shared/components/base/Btn/types";
import InventoryItemFilterForm from "@/frontend/components/Logistics/InventoryItemFilterForm/index.vue";
import InventoryCargoGrid from "@/frontend/components/Logistics/InventoryCargoGrid/index.vue";
import type { PinnedPlacement } from "@/frontend/components/CargoGridViewer/arrangement";
import InventoryLedgerTables from "@/frontend/components/Logistics/InventoryLedgerTables/index.vue";
import {
  type InventoryItem,
  type Vehicle,
  useVehicleInventory,
  useVehicleInventoryItems,
  useVehicleInventoryStock,
  useDestroyVehicleInventory,
  useArrangeVehicleInventoryStock,
  useDestroyVehicleInventoryItem,
} from "@/services/fyApi";
import {
  containersForVolume,
  encodeContainerCounts,
} from "@/frontend/components/CargoGridViewer/constants";
import { setsFromStock } from "@/frontend/components/CargoGrids/stockSets";
import { useInventoryItemFilters } from "@/frontend/composables/useInventoryItemFilters";
import { useInventoryStockList } from "@/frontend/composables/useInventoryStockList";
import type {
  InventoryStockRecord,
  InventoryTarget,
} from "@/frontend/types/logistics";
import { useLedgerTab } from "@/frontend/composables/useLedgerTab";
import { useI18n } from "@/shared/composables/useI18n";
import { validationErrorFrom } from "@/shared/utils/ApiErrors";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { useComlink } from "@/shared/composables/useComlink";
import { useTransferModal } from "@/frontend/composables/useTransferModal";
import { useVehicleRoute } from "@/frontend/composables/useVehicleRoute";
import { AppConfirmTonesEnum } from "@/shared/components/AppConfirm/types";

type Props = {
  vehicle: Vehicle;
};

const props = defineProps<Props>();

const { t } = useI18n();
const comlink = useComlink();
const { displaySuccess, displayAlert, displayConfirm } = useAppNotifications();

const vehicleId = computed(() => props.vehicle.id);

const { activeTab } = useLedgerTab(["grid"]);

const target = computed<InventoryTarget>(() => ({
  kind: "vehicle",
  vehicleId: vehicleId.value,
}));

const { data: inventory, refetch: refetchInventory } =
  useVehicleInventory(vehicleId);

const {
  data: stockData,
  isLoading: stockLoading,
  refetch: refetchStock,
} = useVehicleInventoryStock(vehicleId);

const { stockRecords } = useInventoryStockList(stockData);

const refetchAll = async () => {
  await refetchLogItems();
};

const { getQuery, isFilterSelected } = useInventoryItemFilters(refetchAll);

const queryParams = computed(() => ({
  q: getQuery(),
}));

const {
  data: items,
  refetch: refetchLogItems,
  ...logAsyncStatus
} = useVehicleInventoryItems(vehicleId, queryParams);

const logLoading = logAsyncStatus.isLoading;

const itemsList = computed<InventoryItem[]>(() => items.value?.items ?? []);

const activeRecords = computed<(InventoryItem | InventoryStockRecord)[]>(() =>
  activeTab.value === "log" ? itemsList.value : stockRecords.value,
);

const refetch = async () => {
  await refetchInventory();
  await refetchLogItems();
  await refetchStock();
};

const hasCargo = computed(() => (inventory.value?.entriesCount ?? 0) > 0);

// A wishlist ship can still be emptied of cargo it carried in, but nothing new
// goes aboard.
const readonly = computed(() => props.vehicle.wanted);

const toVehicle = useVehicleRoute();

const stockItemRoute = (slug?: string) =>
  toVehicle("hangar-vehicle-cargo-item", props.vehicle, { item: slug ?? "" });

// Players stash cargo outside the grid and personal inventory is not cargo, so
// the capacity is reported rather than enforced.
const cargoCapacity = computed(() => props.vehicle.model?.metrics?.cargo ?? 0);
const shipInventory = computed(
  () => props.vehicle.model?.metrics?.personalInventory ?? 0,
);
// One bucket holds everything a ship carries, so it is measured against
// everything a ship can hold: the grid plus the storage container.
const totalCapacity = computed(() => cargoCapacity.value + shipInventory.value);
// Gear counted per piece fills the hold too, so the figure is what everything
// aboard measures rather than only what was entered in SCU.
const storedScu = computed(() => inventory.value?.totalVolumeScu ?? 0);
const unmeasuredCount = computed(() => inventory.value?.unmeasuredCount ?? 0);
const remainingScu = computed(() =>
  Math.max(0, totalCapacity.value - storedScu.value),
);
const overCapacity = computed(
  () => totalCapacity.value > 0 && storedScu.value > totalCapacity.value,
);

// The viewer loads what the ship is carrying itself; the measured volume,
// counted out into crates, is what it falls back to.
const cargoGridsRoute = computed(() => ({
  name: "cargo-grids",
  query: {
    ship: props.vehicle.model?.slug,
    vehicle: props.vehicle.id,
    containers: encodeContainerCounts(containersForVolume(storedScu.value)),
  },
}));

// It packs the hold it is given, so it is only worth opening once the ship both
// has a grid and carries something to put in it.
const showCargoGridsLink = computed(
  () =>
    !!props.vehicle.model?.slug &&
    cargoCapacity.value > 0 &&
    setsFromStock(stockData.value ?? []).length > 0,
);

// Only once the ship has an inventory to move out of -- one does not exist
// until something is put in it.
const canTransfer = computed(() => !!inventory.value?.id && hasCargo.value);

const { openTransferModal, openTransferForSelection } = useTransferModal({
  source: () => inventory.value,
  records: () => stockRecords.value,
  onSent: () => Promise.all([refetchStock(), refetchAll(), refetchInventory()]),
});
const openItemModal = (initialEntryType: "deposit" | "withdrawal") => {
  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/Logistics/InventoryItemModal/index.vue"),
    props: {
      target: target.value,
      initialEntryType,
    },
  });
};

const openCsvImportModal = () => {
  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/Logistics/CsvImportModal/index.vue"),
    props: { target: target.value },
  });
};

const destroyItemMutation = useDestroyVehicleInventoryItem();

const destroyEntry = (entry: InventoryItem) => {
  displayConfirm({
    tone: AppConfirmTonesEnum.DANGER,
    text: t("messages.logistics.inventoryItem.destroy.confirm"),
    onConfirm: async () => {
      try {
        await destroyItemMutation.mutateAsync({
          vehicleId: vehicleId.value,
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

const clearCargoMutation = useDestroyVehicleInventory();

const arrangeMutation = useArrangeVehicleInventoryStock();

const arrange = async (placements: PinnedPlacement[]) => {
  try {
    await arrangeMutation.mutateAsync({
      vehicleId: vehicleId.value,
      data: { placements },
    });
  } catch {
    displayAlert({ text: t("messages.logistics.arrange.failure") });
  }

  await refetchStock();
};

const clearCargo = () => {
  displayConfirm({
    tone: AppConfirmTonesEnum.DANGER,
    text: t("messages.logistics.vehicleInventory.clear.confirm"),
    onConfirm: async () => {
      try {
        await clearCargoMutation.mutateAsync({ vehicleId: vehicleId.value });

        displaySuccess({
          text: t("messages.logistics.vehicleInventory.clear.success"),
        });

        await refetch();
      } catch (error) {
        // The API says why when it refuses -- a contract still delivering into
        // the hold, or a transfer still waiting -- and that is the thing to show.
        const { errors } = validationErrorFrom(error);

        displayAlert({
          text:
            errors[0]?.messages[0]?.message ??
            t("messages.logistics.vehicleInventory.clear.failure"),
        });
      }
    },
  });
};

onMounted(() => {
  comlink.on("inventory-item-created", () => void refetch());
});
</script>

<template>
  <VehicleTabLayout class="vehicle-cargo">
    <!-- `placeholders`, so both views draw their own wait. The two tables
         take a loading flag already and hold themselves open with a header and
         a page of placeholder rows; the log view was the one that never got
         the chance, since only the stock view turns the frame's spinner off. -->
    <FilteredList
      name="vehicle-inventory-items"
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

      <!-- What belongs to this hold rather than to holds in general: the grid
           it is stowed on, and emptying it. Over the table, because that is
           what they act on. -->
      <template #actions-right>
        <Btn
          v-if="showCargoGridsLink"
          :size="BtnSizesEnum.SM"
          :to="cargoGridsRoute"
          :aria-label="t('actions.logistics.viewCargoGrid')"
          :title="t('actions.logistics.viewCargoGrid')"
          data-test="vehicle-cargo-grids-link"
        >
          <i class="fa-light fa-cube" />
        </Btn>
        <!-- Nothing to empty, nothing to open: the menu is its only entry. -->
        <BtnDropdown v-if="hasCargo" :size="BtnSizesEnum.SM">
          <Btn
            :size="BtnSizesEnum.SM"
            :tone="BtnTonesEnum.DANGER"
            @click="clearCargo"
          >
            <i class="fa-duotone fa-trash" />
            <span>{{ t("actions.logistics.clearCargo") }}</span>
          </Btn>
        </BtnDropdown>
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
          :ship-slug="vehicle.model?.slug"
          :module-ids="vehicle.modelModuleIds"
          :arrangeable="!readonly"
          @arrange="arrange"
        />
        <InventoryLedgerTables
          v-else
          :active-tab="activeTab"
          :stock-records="stockRecords"
          :log-records="itemsList"
          :stock-loading="stockLoading"
          :log-loading="logLoading"
          :stock-selectable="canTransfer"
          show-notes
        >
          <template v-if="canTransfer" #stock-actions="{ record }">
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
          <template v-if="canTransfer" #stock-selected-actions="{ selected }">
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
            <BtnGroup>
              <Btn
                :size="BtnSizesEnum.SM"
                :tone="BtnTonesEnum.DANGER"
                :aria-label="t('actions.logistics.destroyEntry')"
                :title="t('actions.logistics.destroyEntry')"
                @click="destroyEntry(record as InventoryItem)"
              >
                <i class="fa-duotone fa-trash" />
              </Btn>
            </BtnGroup>
          </template>
        </InventoryLedgerTables>
      </template>
    </FilteredList>

    <template #side>
      <!-- The same actions a hangar inventory puts here, in the same order and
           behind the same icons: the two hold the same goods and differ only in
           what is carrying them. What acts on this hold in particular is in the
           menu over the table instead. -->
      <div class="vehicle-cargo__actions">
        <Btn
          v-if="!readonly"
          data-test="vehicle-cargo-deposit"
          @click="openItemModal('deposit')"
        >
          <i class="fa-duotone fa-arrow-down-to-square" />
          {{ t("actions.logistics.deposit") }}
        </Btn>
        <Btn @click="openItemModal('withdrawal')">
          <i class="fa-duotone fa-arrow-up-from-square" />
          {{ t("actions.logistics.withdraw") }}
        </Btn>
        <Btn v-if="!readonly" @click="openCsvImportModal">
          <i class="fa-duotone fa-file-csv" />
          {{ t("actions.logistics.importCsv") }}
        </Btn>
        <Btn
          :to="{ name: 'hangar-inventories' }"
          data-test="vehicle-cargo-inventories-link"
        >
          <i class="fa-duotone fa-boxes-stacked" />
          {{ t("nav.hangar.inventories") }}
        </Btn>
      </div>

      <MetricsCard :title="t('nav.hangar.vehicleCargo')" variant="slim">
        <div class="vehicle-cargo-capacity">
          <span
            class="vehicle-cargo-capacity-value"
            :class="{ over: overCapacity }"
          >
            {{ storedScu }}
            <template v-if="totalCapacity > 0">
              / {{ totalCapacity }}
            </template>
            SCU
          </span>
          <span
            v-if="totalCapacity > 0"
            class="vehicle-cargo-capacity-breakdown"
          >
            <span v-if="cargoCapacity > 0">
              {{ t("labels.logistics.cargoGrid") }}: {{ cargoCapacity }} SCU
            </span>
            <span v-if="shipInventory > 0">
              {{ t("labels.logistics.shipInventory") }}: {{ shipInventory }} SCU
            </span>
            <span v-if="!overCapacity" class="vehicle-cargo-capacity-remaining">
              {{ t("labels.logistics.remaining") }}: {{ remainingScu }} SCU
            </span>
          </span>
          <span v-if="overCapacity" class="vehicle-cargo-capacity-hint">
            {{ t("labels.logistics.overCapacity") }}
          </span>
          <!-- A hold measured from what the catalogues know is a floor, so it says
               where it stopped counting rather than presenting a guess as a fact. -->
          <span
            v-if="unmeasuredCount > 0"
            class="vehicle-cargo-capacity-hint muted"
          >
            {{ t("labels.logistics.unmeasured", { count: unmeasuredCount }) }}
          </span>
        </div>
      </MetricsCard>
    </template>
  </VehicleTabLayout>
</template>

<style lang="scss" scoped>
.vehicle-cargo {
  &-capacity {
    display: flex;
    flex-direction: column;
    gap: 6px;
  }

  &-capacity-value {
    font-size: 1.4em;
    font-weight: 700;

    &.over {
      color: $danger;
    }
  }

  &-capacity-breakdown {
    display: flex;
    flex-direction: column;
    gap: 2px;
    font-size: 0.85em;
    opacity: 0.75;
  }

  &-capacity-remaining {
    font-weight: 600;
  }

  &__actions {
    display: flex;
    flex-direction: column;
    gap: 8px;

    > * {
      width: 100%;
    }
  }

  &-capacity-hint {
    font-size: 0.85em;
    color: $danger;

    &.muted {
      color: $gray-light;
    }
  }
}
</style>
