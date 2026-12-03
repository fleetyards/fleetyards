<script lang="ts">
export default {
  name: "LogisticsTransferTable",
};
</script>

<script lang="ts" setup>
import BaseTable from "@/shared/components/base/Table/index.vue";
import type { BaseTableCol } from "@/shared/components/base/Table/types";
import Btn from "@/shared/components/base/Btn/index.vue";
import BtnGroup from "@/shared/components/base/BtnGroup/index.vue";
import CatalogueItemPopover from "@/frontend/components/CatalogueItemPopover/index.vue";
import {
  BtnSizesEnum,
  BtnTonesEnum,
  BtnVariantsEnum,
} from "@/shared/components/base/Btn/types";
import Pill from "@/shared/components/base/Pill/index.vue";
import { PillVariantsEnum } from "@/shared/components/base/Pill/types";
import { useI18n } from "@/shared/composables/useI18n";
import type { InventoryTransfer } from "@/services/fyApi";
import { useLotLabel } from "@/frontend/composables/useStockLots";

type Props = {
  transfers: InventoryTransfer[];
  // Which side the viewer is on, which decides what they can do about it.
  direction: "incoming" | "outgoing";
  loading?: boolean;
  busy?: boolean;
  // Drawn as a row inside the table's own frame, rather than as a panel under
  // an empty header.
  emptyVisible?: boolean;
};

const props = withDefaults(defineProps<Props>(), {
  loading: false,
  busy: false,
});

const emit = defineEmits<{
  accept: [InventoryTransfer];
  decline: [InventoryTransfer];
  cancel: [InventoryTransfer];
  report: [InventoryTransfer];
}>();

const { t, l, toQuantity } = useI18n();
const { lotLabel } = useLotLabel();

// Waiting is the only state that asks anything of the reader; the rest are
// history, which is what the neutral variant is for.
const STATE_VARIANTS: Record<string, `${PillVariantsEnum}`> = {
  pending: PillVariantsEnum.WARNING,
  completed: PillVariantsEnum.SUCCESS,
  declined: PillVariantsEnum.DANGER,
  cancelled: PillVariantsEnum.NEUTRAL,
  expired: PillVariantsEnum.NEUTRAL,
};

const columns = computed<BaseTableCol<InventoryTransfer>[]>(() => [
  {
    name: "from",
    label: t("labels.logistics.sender"),
    minWidth: "150px",
  },
  {
    name: "to",
    label: t("labels.logistics.recipient"),
    minWidth: "150px",
  },
  {
    name: "contents",
    label: t("labels.logistics.contents"),
    flexGrow: 2,
  },
  {
    name: "state",
    label: t("labels.logistics.state"),
    width: "130px",
  },
  {
    // Wide enough for a formatted date on one line; the raw ISO string it used
    // to print wrapped in half the space this needs.
    name: "createdAt",
    label: t("labels.logistics.sentAt"),
    width: "170px",
    mobile: false,
    sortable: true,
    attributeKey: "createdAt",
  },
]);

// Both halves: whose it is, and which of their inventories. The inventory name
// alone says "Caterpillar" without saying whose, and two people's inventories
// can share a name.
const from = (transfer: InventoryTransfer) => ({
  party: transfer.sender?.name,
  inventory: transfer.source?.name,
});

// `destinationParty` is who holds the destination; `recipient` is who it was
// addressed to. A pending transfer has only the second, a delivered one only
// the first -- and reading the inventory's name as the party's, which is what
// this did before, printed "Main / Main".
const to = (transfer: InventoryTransfer) => ({
  party: transfer.destinationParty?.name ?? transfer.recipient?.name,
  inventory: transfer.destination?.name,
});

// Only a transfer still waiting can be answered, and only the side that did not
// send it answers. The API decides this too -- this is what to render, not what
// is permitted.
const canAnswer = (transfer: InventoryTransfer) =>
  transfer.state === "pending" && props.direction === "incoming";

const canCancel = (transfer: InventoryTransfer) =>
  transfer.state === "pending" && props.direction === "outgoing";
</script>

<template>
  <BaseTable
    :records="transfers"
    :columns="columns"
    primary-key="id"
    :loading="loading"
    :empty-visible="emptyVisible"
  >
    <template #col-from="{ record }">
      <!-- One element, because the cell is a flex row with `space-between`:
           two siblings get pushed to opposite ends of the column. -->
      <span class="transfer-endpoint">
        <span class="transfer-party">
          {{ from(record as InventoryTransfer).party }}
        </span>
        <span
          v-if="from(record as InventoryTransfer).inventory"
          class="transfer-place"
        >
          {{ from(record as InventoryTransfer).inventory }}
        </span>
      </span>
    </template>

    <template #col-to="{ record }">
      <!-- One element, because the cell is a flex row with `space-between`:
           two siblings get pushed to opposite ends of the column. -->
      <span class="transfer-endpoint">
        <span class="transfer-party">
          {{ to(record as InventoryTransfer).party }}
        </span>
        <span
          v-if="to(record as InventoryTransfer).inventory"
          class="transfer-place"
        >
          {{ to(record as InventoryTransfer).inventory }}
        </span>
      </span>
    </template>

    <template #col-contents="{ record }">
      <!-- One element, because the cell is a flex row with `space-between`:
           the goods and the contract they are for would otherwise be pushed to
           opposite ends of the column. -->
      <div class="transfer-contents-cell">
        <ul class="transfer-contents">
          <li
            v-for="line in (record as InventoryTransfer).lines"
            :key="line.id"
          >
            <span class="transfer-contents-name">
              {{ line.name }}
              <span
                v-if="lotLabel(line)"
                class="transfer-contents-lot"
                :data-test="`transfer-line-lot-${line.id}`"
              >
                {{ lotLabel(line) }}
              </span>
            </span>
            <span class="transfer-contents-amount">
              {{ toQuantity(line.quantity) }}
              {{ t(`labels.logistics.units.${line.unit}`) }}
            </span>
          </li>
        </ul>

        <!-- After the goods, which are what the column is about: this says
             what they were for. Only a transfer naming a contract counts
             towards one, so a delivery that will never count says so here
             rather than leaving somebody to wonder why a bar has not moved. -->
        <span
          v-if="(record as InventoryTransfer).contract"
          class="transfer-contract"
        >
          {{ t("labels.logistics.forContract") }}
          <router-link
            :to="{
              name: 'fleet-contract',
              params: {
                slug: (record as InventoryTransfer).contract!.fleetSlug,
                contract: (record as InventoryTransfer).contract!.slug,
              },
            }"
            data-test="transfer-contract-link"
          >
            <i class="fa-duotone fa-clipboard-list" />
            <CatalogueItemPopover
              :item="{
                type: 'FleetContract',
                slug: (record as InventoryTransfer).contract!.slug,
                fleetSlug: (record as InventoryTransfer).contract!.fleetSlug,
                name: (record as InventoryTransfer).contract!.title,
              }"
              :link="false"
              :focusable="false"
            />
          </router-link>
        </span>
      </div>
    </template>

    <template #col-state="{ record }">
      <Pill
        uppercase
        :variant="
          STATE_VARIANTS[(record as InventoryTransfer).state] ??
          PillVariantsEnum.NEUTRAL
        "
        :data-test="`transfer-state-${(record as InventoryTransfer).state}`"
      >
        {{
          t(
            `labels.logistics.transferStates.${(record as InventoryTransfer).state}`,
          )
        }}
      </Pill>
    </template>

    <template #col-createdAt="{ record }">
      <span
        v-if="(record as InventoryTransfer).createdAt"
        class="transfer-date"
      >
        {{
          l((record as InventoryTransfer).createdAt!, "datetime.formats.short")
        }}
      </span>
    </template>

    <template #actions="{ record }">
      <BtnGroup
        v-if="
          canAnswer(record as InventoryTransfer) ||
          canCancel(record as InventoryTransfer)
        "
      >
        <Btn
          v-if="canAnswer(record as InventoryTransfer)"
          :size="BtnSizesEnum.SM"
          :disabled="busy"
          :data-test="`transfer-accept-${(record as InventoryTransfer).id}`"
          @click="emit('accept', record as InventoryTransfer)"
        >
          {{ t("actions.logistics.acceptTransfer") }}
        </Btn>
        <Btn
          v-if="canAnswer(record as InventoryTransfer)"
          :size="BtnSizesEnum.SM"
          :tone="BtnTonesEnum.DANGER"
          :disabled="busy"
          :data-test="`transfer-decline-${(record as InventoryTransfer).id}`"
          @click="emit('decline', record as InventoryTransfer)"
        >
          {{ t("actions.logistics.declineTransfer") }}
        </Btn>
        <Btn
          v-if="canAnswer(record as InventoryTransfer)"
          :size="BtnSizesEnum.SM"
          :variant="BtnVariantsEnum.BARE"
          :aria-label="t('actions.logistics.reportTransfer')"
          :title="t('actions.logistics.reportTransfer')"
          :disabled="busy"
          :data-test="`transfer-report-${(record as InventoryTransfer).id}`"
          @click="emit('report', record as InventoryTransfer)"
        >
          <i class="fa-duotone fa-flag" />
        </Btn>
        <Btn
          v-if="canCancel(record as InventoryTransfer)"
          :size="BtnSizesEnum.SM"
          :tone="BtnTonesEnum.DANGER"
          :disabled="busy"
          :data-test="`transfer-cancel-${(record as InventoryTransfer).id}`"
          @click="emit('cancel', record as InventoryTransfer)"
        >
          {{ t("actions.logistics.cancelTransfer") }}
        </Btn>
      </BtnGroup>
    </template>
  </BaseTable>
</template>

<style lang="scss" scoped>
// The whole cell: the shipment, and what it was shipped for, stacked.
.transfer-contents-cell {
  display: flex;
  flex-direction: column;
  flex: 1;
  min-width: 0;
}

.transfer-contents {
  padding: 0;
  margin: 0;
  list-style: none;

  li {
    display: flex;
    gap: 1rem;
    justify-content: space-between;
    padding: 0.1rem 0;
  }
}

// One address, not two values: "MARU Inc. · Main" sitting against itself.
.transfer-endpoint {
  display: inline-flex;
  flex-wrap: wrap;
  align-items: baseline;
  min-width: 0;
}

.transfer-place {
  font-size: 0.85em;
  opacity: 0.7;

  &::before {
    padding: 0 0.35rem;
    content: "·";
  }
}

.transfer-date {
  white-space: nowrap;
}

.transfer-contents-amount {
  white-space: nowrap;
  opacity: 0.7;
}

.transfer-contents-lot {
  margin-left: 0.35rem;
  font-size: 0.85em;
  white-space: nowrap;
  opacity: 0.7;
}

// Under the goods rather than a column of its own: most transfers name no
// contract, and an empty column on every row buys nothing. No margin of its
// own -- the list's own row padding is the whole gap.
.transfer-contract {
  display: inline-flex;
  align-self: flex-start;
  align-items: baseline;
  gap: 5px;
  // The cell's own size: this is a line of the contents, not a footnote to it.
  color: $gray-light;

  a {
    display: inline-flex;
    align-items: baseline;
    gap: 6px;
    color: $gold;

    &:hover {
      color: lighten($gold, 10%);
    }
  }
}
</style>
