<script lang="ts">
export default {
  name: "InventoryPanel",
};
</script>

<script lang="ts" setup>
import LocationName from "@/frontend/components/LocationName/index.vue";
import type { RouteLocationRaw } from "vue-router";
import Panel from "@/shared/components/base/Panel/index.vue";
import PanelHeading from "@/shared/components/base/Panel/Heading/index.vue";
import PanelBody from "@/shared/components/base/Panel/Body/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import PanelUserTag from "@/frontend/components/base/PanelUserTag/index.vue";
import { BtnVariantsEnum } from "@/shared/components/base/Btn/types";
import {
  containersForVolume,
  encodeContainerCounts,
} from "@/frontend/components/CargoGridViewer/constants";
import { useI18n } from "@/shared/composables/useI18n";
import { HeadingLevelEnum } from "@/shared/components/base/Heading/types";
import type { InventoryPanelRecord } from "@/frontend/types/logistics";
import type { MemberContact } from "@/frontend/components/base/MemberContactMenu/types";
import { useInventoryImage } from "@/frontend/composables/useInventoryImage";

type Props = {
  inventory: InventoryPanelRecord;
  to: RouteLocationRaw;
  manager?: MemberContact;
  editable?: boolean;
};

const props = withDefaults(defineProps<Props>(), {
  manager: undefined,
  editable: false,
});

const emit = defineEmits<{ edit: [] }>();

const { t, toQuantity } = useI18n();

const totalScu = computed(() => props.inventory.totalScu ?? 0);

const totalUnits = computed(() => props.inventory.totalUnits ?? 0);

// Stock that has left on a transfer nobody has answered yet. The withdrawal is
// real, so it is already out of the totals -- saying so is the difference
// between "sent" and "lost".
const inTransit = computed(() => ({
  scu: props.inventory.inTransitScu ?? 0,
  units: props.inventory.inTransitUnits ?? 0,
}));

const hasInTransit = computed(
  () => inTransit.value.scu > 0 || inTransit.value.units > 0,
);

// A shipment can carry bulk cargo and counted gear at once, and the two do not
// add up -- so both are named. Showing one and dropping the other would report
// less in transit than there is.
const inTransitLabel = computed(() =>
  [
    inTransit.value.scu > 0 ? `${inTransit.value.scu} SCU` : undefined,
    inTransit.value.units > 0 ? `${inTransit.value.units} Units` : undefined,
  ]
    .filter(Boolean)
    .join(" + "),
);

// A ship says where its inventory is far better than a free-text location does.
const subtitle = computed(
  () =>
    props.inventory.vehicle?.name ||
    props.inventory.location ||
    (props.inventory.personal
      ? t("labels.logistics.personalInventory")
      : undefined),
);

// The place, as a link where it is one of ours. A ship's inventory has none.
const linkedPlace = computed(() =>
  props.inventory.vehicle ? undefined : props.inventory.linkedLocation,
);

// Everything a ship can hold: the cargo grid plus its own storage container.
const cargoCapacity = computed(
  () =>
    (props.inventory.vehicle?.model?.cargo ?? 0) +
    (props.inventory.vehicle?.model?.personalInventory ?? 0),
);

// What the hold carries, against what it can carry where that is known.
const scuLabel = computed(() =>
  [
    toQuantity(totalScu.value),
    cargoCapacity.value > 0 ? `/ ${toQuantity(cargoCapacity.value)}` : null,
    t("labels.logistics.units.scu"),
  ]
    .filter(Boolean)
    .join(" "),
);

const overCapacity = computed(
  () => cargoCapacity.value > 0 && totalScu.value > cargoCapacity.value,
);

// The viewer loads what the ship is carrying itself; the measured volume,
// counted out into crates, is what it falls back to.
const cargoGridsRoute = computed(() => ({
  name: "cargo-grids",
  query: {
    ship: props.inventory.vehicle?.model?.slug,
    vehicle: props.inventory.vehicle?.id,
    containers: encodeContainerCounts(
      containersForVolume(props.inventory.totalVolumeScu ?? 0),
    ),
  },
}));

// It packs the hold it is given, so it is only worth offering once the ship
// both has a grid and carries something to put in it.
const showCargoGridsLink = computed(
  () =>
    !!props.inventory.vehicle?.model?.slug &&
    (props.inventory.vehicle?.model?.cargo ?? 0) > 0 &&
    (props.inventory.totalVolumeScu ?? 0) >= 1,
);

const { image } = useInventoryImage(() => props.inventory);
</script>

<template>
  <Panel
    :bg-image="image"
    :data-test="`inventory-panel-${inventory.slug}`"
    class="inventory-panel"
  >
    <PanelHeading shadow="top" :level="HeadingLevelEnum.H2">
      <template #default>
        <router-link :to="to">
          {{ inventory.name }}
        </router-link>
      </template>
      <template v-if="subtitle || linkedPlace" #subtitle>
        <LocationName
          v-if="linkedPlace"
          :text="inventory.location"
          :linked="linkedPlace"
        />
        <template v-else>{{ subtitle }}</template>
      </template>
      <template v-if="editable || showCargoGridsLink" #actions>
        <Btn
          v-if="showCargoGridsLink"
          v-tooltip="t('actions.logistics.viewCargoGrid')"
          :variant="BtnVariantsEnum.BARE"
          :to="cargoGridsRoute"
          :aria-label="t('actions.logistics.viewCargoGrid')"
          class="inventory-panel-cargo-grids"
          data-test="inventory-panel-cargo-grids"
        >
          <i class="fa-light fa-cube" />
        </Btn>
        <Btn
          v-if="editable"
          :variant="BtnVariantsEnum.BARE"
          class="inventory-panel-edit"
          @click.prevent="emit('edit')"
        >
          <i class="fa-duotone fa-pen" />
        </Btn>
      </template>
    </PanelHeading>
    <PanelBody class="inventory-panel-body" rounded="bottom">
      <PanelUserTag
        v-if="manager"
        :label="t('labels.logistics.managedBy')"
        :member="manager"
      />
      <div class="inventory-panel-counts">
        <div class="inventory-panel-count">
          <span class="inventory-panel-count-number">
            {{ inventory.entriesCount }}
          </span>
          <span class="inventory-panel-count-label">
            {{ t("labels.logistics.entriesCount") }}
          </span>
        </div>
        <template v-if="totalScu > 0 || totalUnits > 0">
          <span class="inventory-panel-count-separator">|</span>
          <span
            v-if="totalScu > 0"
            class="inventory-panel-count-unit"
            :class="{ 'inventory-panel-count-over': overCapacity }"
          >
            {{ scuLabel }}
          </span>
          <span
            v-if="totalScu > 0 && totalUnits > 0"
            class="inventory-panel-count-separator"
            >|</span
          >
          <span v-if="totalUnits > 0" class="inventory-panel-count-unit">
            {{ toQuantity(totalUnits) }}
            {{ t("labels.logistics.units.units") }}
          </span>
        </template>
      </div>

      <p
        v-if="hasInTransit"
        v-tooltip="t('labels.logistics.inTransitHint')"
        class="inventory-panel-in-transit"
        data-test="inventory-panel-in-transit"
      >
        <i class="fa-duotone fa-truck-fast" />
        {{ t("labels.logistics.inTransitAmount", { amount: inTransitLabel }) }}
      </p>
    </PanelBody>
  </Panel>
</template>

<style lang="scss" scoped>
.inventory-panel {
  .inventory-panel-in-transit {
    margin: 0.35rem 0 0;
    font-size: 0.85em;
    opacity: 0.75;
  }

  .inventory-panel-body {
    flex: 1;
    display: flex;
    align-items: flex-end;
    min-height: 60px;
  }

  &-edit,
  &-cargo-grids {
    font-size: 1.125rem;

    > :first-child {
      font-size: 1.125rem;
    }
  }

  &-counts {
    display: flex;
    align-items: baseline;
    gap: 8px;
    text-shadow:
      0 1px 4px rgba(0, 0, 0, 0.8),
      0 0 12px rgba(0, 0, 0, 0.6);
  }

  &-count {
    display: flex;
    align-items: baseline;
    gap: 6px;
  }

  &-count-number {
    font-size: 2em;
    font-weight: 700;
    line-height: 1;
    color: #fff;
  }

  &-count-label {
    font-size: 0.8em;
    color: $gray-light;
    text-transform: uppercase;
    letter-spacing: 0.05em;
  }

  &-count-separator {
    color: $gray-light;
    opacity: 0.4;
  }

  &-count-unit {
    font-size: 0.85em;
    color: $gray-light;
  }

  &-count-over {
    color: $danger;
  }
}
</style>
