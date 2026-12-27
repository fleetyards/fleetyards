<script lang="ts">
export default {
  name: "HangarVehicleLoadoutsPage",
};
</script>

<script lang="ts" setup>
import LoadoutPaint from "@/frontend/components/Loadout/Paint/index.vue";
import LoadoutContracts from "@/frontend/components/Loadout/Contracts/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import BtnDropdown from "@/shared/components/base/BtnDropdown/index.vue";
import BtnGroup from "@/shared/components/base/BtnGroup/index.vue";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import Pill from "@/shared/components/base/Pill/index.vue";
import InlineEditableList from "@/shared/components/InlineEditableList/index.vue";
import VehicleTabLayout from "@/frontend/components/Vehicles/TabLayout/index.vue";

import { useI18n } from "@/shared/composables/useI18n";
import { useVehicleModals } from "@/frontend/composables/useVehicleModals";
import { useVehicleRoute } from "@/frontend/composables/useVehicleRoute";
import {
  type SystemLoadout,
  useSystemLoadouts,
} from "@/frontend/composables/useSystemLoadouts";
import { compareLoadoutsRoute } from "@/frontend/utils/compareShip";
import { useLoadoutEditor } from "@/frontend/composables/useLoadoutEditor";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { firstErrorMessageFrom } from "@/shared/utils/ApiErrors";
import { useVehicleMutations } from "@/frontend/composables/useVehicleMutations";
import { VehicleLoadoutTabsEnum } from "@/frontend/components/Vehicles/LoadoutModal/types";
import {
  type Vehicle,
  type VehicleLoadout,
  type VehicleLoadoutInput,
  useVehicleLoadouts,
  useUpdateVehicleLoadout,
  useDestroyVehicleLoadout,
  useActivateVehicleLoadout,
  useDeactivateVehicleLoadout,
  getVehicleLoadoutsQueryKey,
  VehicleLoadoutKindEnum,
  ModelProductionStatusEnum,
} from "@/services/fyApi";
import type { RouteLocationRaw } from "vue-router";
import { useQueryClient } from "@tanstack/vue-query";
import { PillVariantsEnum } from "@/shared/components/base/Pill/types";

type Props = {
  vehicle: Vehicle;
};

const props = defineProps<Props>();

const { t } = useI18n();
const queryClient = useQueryClient();

const { data: loadouts, isLoading } = useVehicleLoadouts(props.vehicle.id);

// The API refuses a loadout of either kind for a ship still in concept or
// production, so the page does not offer one.
const flightReady = computed(
  () =>
    props.vehicle.model?.productionStatus ===
    ModelProductionStatusEnum.FLIGHT_READY,
);

const loadoutItems = computed(() => (loadouts.value as VehicleLoadout[]) || []);

const { systemLoadouts } = useSystemLoadouts(
  () => props.vehicle.model,
  () => props.vehicle,
);

const editableList = ref<{
  editingId: string | null;
  finishEdit: () => void;
} | null>(null);

const { invalidateVehiclePage } = useVehicleMutations();

// The vehicle carries its active loadout, which the header's stats are read
// from.
const invalidateLoadouts = () => {
  void queryClient.invalidateQueries({
    queryKey: getVehicleLoadoutsQueryKey(props.vehicle.id),
  });
  void invalidateVehiclePage(props.vehicle);
};

// Edit
const editForm = ref<VehicleLoadoutInput>({});

// A fleetyards loadout has no url to edit; its fitting is changed in the
// loadout editor.
const editingLink = ref(true);

const onStartEdit = (record: VehicleLoadout) => {
  editingLink.value = record.kind === VehicleLoadoutKindEnum.LINK;
  editForm.value = editingLink.value
    ? { name: record.name, url: record.url || "" }
    : { name: record.name };
};

const updateMutation = useUpdateVehicleLoadout({
  mutation: { onSettled: invalidateLoadouts },
});

const onSaveEdit = async () => {
  const id = editableList.value?.editingId;
  if (!id) return;

  await updateMutation.mutateAsync({
    vehicleId: props.vehicle.id,
    id,
    data: editForm.value,
  });

  editableList.value?.finishEdit();
};

// Delete
const destroyMutation = useDestroyVehicleLoadout({
  mutation: { onSettled: invalidateLoadouts },
});

const onDestroy = async (record: VehicleLoadout) => {
  await destroyMutation.mutateAsync({
    vehicleId: props.vehicle.id,
    id: record.id,
  });
};

// A fleetyards loadout is fitted in the loadout editor, not inline.
const { openLoadoutModal, openLoadoutView } = useVehicleModals();

// The new-loadout button stays, disabled with its reason, on a ship that is not
// flight ready; an existing loadout on one has no fitting to open.
const { loadoutEditorAvailable } = useLoadoutEditor();

const fittingEditable = computed(() => loadoutEditorAvailable(props.vehicle));

// Every loadout is edited in the editor where it is available, a linked one
// by its name and address.
const editLoadout = (record: VehicleLoadout) => {
  openLoadoutModal(props.vehicle, {
    editable: true,
    loadoutId: record.id,
    tab: VehicleLoadoutTabsEnum.MODULES,
  });
};

const vehicleRoute = useVehicleRoute();

// Where a loadout lives: here, or the site its link leads to.
const kindOf = (record: VehicleLoadout) => {
  if (record.kind === VehicleLoadoutKindEnum.FLEETYARDS) return "fleetyards";

  return record.urlSource === "erkul" || record.urlSource === "spviewer"
    ? record.urlSource
    : "link";
};

const loadoutPage = (record: SystemLoadout) =>
  vehicleRoute("hangar-vehicle-loadout", props.vehicle, {
    loadout: record.id,
  });

const compareRoute = (record: SystemLoadout) =>
  compareLoadoutsRoute(props.vehicle.model?.slug ?? "", [record.id]);

const viewFitting = (record: SystemLoadout) => {
  openLoadoutView(props.vehicle, { editable: true, loadout: record });
};

const newFleetyardsLoadout = () => {
  openLoadoutModal(props.vehicle, {
    editable: true,
    newLoadout: true,
    tab: VehicleLoadoutTabsEnum.MODULES,
  });
};

// Activate
const activateMutation = useActivateVehicleLoadout({
  mutation: { onSettled: invalidateLoadouts },
});

// The rows, set from an answer at once, so a second click never reads the
// value the first one already changed while the refetch is on its way.
const updateCachedLoadouts = (
  change: (loadout: VehicleLoadout) => VehicleLoadout,
) =>
  queryClient.setQueryData<VehicleLoadout[]>(
    getVehicleLoadoutsQueryKey(props.vehicle.id),
    (list) => list?.map(change),
  );

const deactivateMutation = useDeactivateVehicleLoadout({
  mutation: { onSettled: invalidateLoadouts },
});

// One switch at a time, so the loadout left active is the last one clicked.
const activating = computed(
  () => activateMutation.isPending.value || deactivateMutation.isPending.value,
);

// Nobody can delete a system loadout, so this is the way back to the stock
// parts.
const onBackToStock = async (record: SystemLoadout) => {
  if (activating.value) return;

  await deactivateMutation.mutateAsync({
    vehicleId: props.vehicle.id,
    id: record.id,
  });
};

// A system loadout stays as the game ships it: changing it starts a loadout of
// the player's own from its parts.
const customize = (record: SystemLoadout) => {
  openLoadoutModal(props.vehicle, {
    editable: true,
    basedOn: record,
    tab: VehicleLoadoutTabsEnum.MODULES,
  });
};

const onActivate = async (record: SystemLoadout) => {
  if (activating.value) return;

  await activateMutation.mutateAsync({
    vehicleId: props.vehicle.id,
    id: record.id,
  });
  updateCachedLoadouts((loadout) => ({
    ...loadout,
    active: loadout.id === record.id,
  }));
};

type RowAction = {
  key: string;
  label: string;
  icon: string;
  disabled: boolean;
  to?: RouteLocationRaw;
  run?: () => unknown;
};

const systemActions = (record: SystemLoadout): RowAction[] => [
  {
    key: "view-fitting",
    label: t("actions.vehicleLoadout.viewLoadout"),
    icon: "fa-duotone fa-up-right-and-down-left-from-center",
    disabled: false,
    run: () => viewFitting(record),
  },
  {
    key: "compare",
    label: t("actions.compare.toStock"),
    icon: "fa-duotone fa-code-compare",
    disabled: false,
    to: compareRoute(record),
  },
  record.active
    ? {
        key: "back-to-stock",
        label: t("actions.vehicleLoadout.backToStock"),
        icon: "fa-duotone fa-rotate-left",
        disabled: activating.value,
        run: () => onBackToStock(record),
      }
    : {
        key: "activate",
        label: t("labels.loadout.activate"),
        icon: "fa-duotone fa-circle-check",
        disabled: activating.value,
        run: () => onActivate(record),
      },
  ...(fittingEditable.value
    ? [
        {
          key: "customize",
          label: t("actions.vehicleLoadout.customize"),
          icon: "fa-duotone fa-pencil",
          disabled: false,
          run: () => customize(record),
        },
      ]
    : []),
];

// Visibility is set in the editor; where the editor is not available it is
// switched here, or a loadout made public could not be hidden again.
const visibilityMutation = useUpdateVehicleLoadout({
  mutation: { onSettled: invalidateLoadouts },
});

const visibilitySaving = visibilityMutation.isPending;

const { displayAlert } = useAppNotifications();

const onToggleSwitch = async (
  record: VehicleLoadout,
  key: "public" | "listed",
) => {
  if (visibilitySaving.value) return;

  try {
    const value = !record[key];
    await visibilityMutation.mutateAsync({
      vehicleId: props.vehicle.id,
      id: record.id,
      data: { [key]: value },
    });
    updateCachedLoadouts((loadout) =>
      loadout.id === record.id ? { ...loadout, [key]: value } : loadout,
    );
  } catch (error) {
    displayAlert({
      text: [t("messages.vehicleLoadout.failure"), firstErrorMessageFrom(error)]
        .filter(Boolean)
        .join(": "),
    });
  }
};
</script>

<template>
  <VehicleTabLayout class="loadouts-page">
    <InlineEditableList
      ref="editableList"
      empty-name="loadouts"
      :items="loadoutItems"
      :loading="isLoading"
      confirm-destroy-text="Are you sure you want to delete this loadout?"
      :hide-edit="fittingEditable"
      @start-edit="onStartEdit"
      @save-edit="onSaveEdit"
      @destroy="onDestroy"
    >
      <template #display="{ item }">
        <div class="loadouts-page__item-display">
          <!-- A name leads to the loadout: its page here, or the build on the
               site it links to. -->
          <router-link
            v-if="item.kind === VehicleLoadoutKindEnum.FLEETYARDS"
            :to="loadoutPage(item)"
            class="loadouts-page__item-name"
            :data-test="`loadout-page-${item.id}`"
          >
            {{ item.name }}
          </router-link>
          <a
            v-else-if="item.url"
            :href="item.url"
            target="_blank"
            rel="noopener"
            class="loadouts-page__item-name"
            :data-test="`loadout-link-${item.id}`"
          >
            {{ item.name }}
          </a>
          <span v-else class="loadouts-page__item-name">
            {{ item.name }}
          </span>
          <LoadoutPaint v-if="item.paint" :paint="item.paint" />
          <div class="loadouts-page__item-badges">
            <Pill
              v-if="item.active"
              :variant="PillVariantsEnum.SUCCESS"
              uppercase
            >
              {{ t("labels.loadout.active") }}
            </Pill>
            <Pill
              v-if="item.public"
              :variant="PillVariantsEnum.NEUTRAL"
              uppercase
              :data-test="`loadout-public-${item.id}`"
            >
              {{ t("labels.loadout.public") }}
            </Pill>
            <Pill
              v-if="item.listed"
              :variant="PillVariantsEnum.NEUTRAL"
              uppercase
              :data-test="`loadout-listed-${item.id}`"
            >
              {{ t("labels.loadout.listedShort") }}
            </Pill>
            <Pill
              :variant="PillVariantsEnum.NEUTRAL"
              uppercase
              :data-test="`loadout-kind-${item.id}`"
            >
              {{ t(`labels.loadout.kinds.${kindOf(item)}`) }}
            </Pill>
          </div>
        </div>
      </template>

      <!-- In the phone's menu the buttons name themselves. -->
      <template #actions="{ item, mobile }">
        <!-- The same buttons on every row, so the badges line up: a linked
             build is viewed on its own site. -->
        <Btn
          v-if="item.kind === VehicleLoadoutKindEnum.FLEETYARDS"
          v-tooltip="t('actions.vehicleLoadout.viewLoadout')"
          :aria-label="t('actions.vehicleLoadout.viewLoadout')"
          :data-test="`loadout-view-fitting-${item.id}`"
          @click="viewFitting(item)"
        >
          <i class="fa-duotone fa-up-right-and-down-left-from-center" />
          <span v-if="mobile">{{
            t("actions.vehicleLoadout.viewLoadout")
          }}</span>
        </Btn>
        <Btn
          v-else
          v-tooltip="t('actions.vehicleLoadout.viewLoadout')"
          :aria-label="t('actions.vehicleLoadout.viewLoadout')"
          :href="item.url"
          :data-test="`loadout-view-link-${item.id}`"
        >
          <i class="fa-duotone fa-up-right-and-down-left-from-center" />
          <span v-if="mobile">{{
            t("actions.vehicleLoadout.viewLoadout")
          }}</span>
        </Btn>
        <!-- The parts of a build on another site are not known here. -->
        <Btn
          v-tooltip="t('actions.compare.toStock')"
          :aria-label="t('actions.compare.toStock')"
          :disabled="item.kind !== VehicleLoadoutKindEnum.FLEETYARDS"
          :to="
            item.kind === VehicleLoadoutKindEnum.FLEETYARDS
              ? compareRoute(item)
              : undefined
          "
          :data-test="`loadout-compare-${item.id}`"
        >
          <i class="fa-duotone fa-code-compare" />
          <span v-if="mobile">{{ t("actions.compare.toStock") }}</span>
        </Btn>
        <Btn
          v-tooltip="
            item.active
              ? t('labels.loadout.active')
              : t('labels.loadout.activate')
          "
          :aria-label="
            item.active
              ? t('labels.loadout.active')
              : t('labels.loadout.activate')
          "
          :disabled="item.active || activating"
          :class="{ 'loadouts-page__activate--active': item.active }"
          :data-test="`loadout-activate-${item.id}`"
          @click="onActivate(item)"
        >
          <i class="fa-duotone fa-circle-check" />
          <span v-if="mobile">
            {{
              item.active
                ? t("labels.loadout.active")
                : t("labels.loadout.activate")
            }}
          </span>
        </Btn>
        <Btn
          v-if="!fittingEditable"
          v-tooltip="
            item.public
              ? t('actions.vehicleLoadout.makePrivate')
              : t('actions.vehicleLoadout.makePublic')
          "
          :aria-label="
            item.public
              ? t('actions.vehicleLoadout.makePrivate')
              : t('actions.vehicleLoadout.makePublic')
          "
          :aria-pressed="item.public"
          :disabled="visibilitySaving"
          :data-test="`loadout-visibility-${item.id}`"
          @click="onToggleSwitch(item, 'public')"
        >
          <i
            :class="
              item.public ? 'fa-duotone fa-eye' : 'fa-duotone fa-eye-slash'
            "
          />
          <span v-if="mobile">
            {{
              item.public
                ? t("actions.vehicleLoadout.makePrivate")
                : t("actions.vehicleLoadout.makePublic")
            }}
          </span>
        </Btn>
        <Btn
          v-if="!fittingEditable && item.listed"
          v-tooltip="t('actions.vehicleLoadout.unlist')"
          :aria-label="t('actions.vehicleLoadout.unlist')"
          :disabled="visibilitySaving"
          :data-test="`loadout-unlist-${item.id}`"
          @click="onToggleSwitch(item, 'listed')"
        >
          <i class="fa-duotone fa-user-slash" />
          <span v-if="mobile">{{ t("actions.vehicleLoadout.unlist") }}</span>
        </Btn>
        <Btn
          v-if="fittingEditable"
          v-tooltip="t('actions.vehicleLoadout.editLoadout')"
          :aria-label="t('actions.vehicleLoadout.editLoadout')"
          :data-test="`loadout-edit-${item.id}`"
          @click="editLoadout(item)"
        >
          <i class="fa-duotone fa-pencil" />
          <span v-if="mobile">{{
            t("actions.vehicleLoadout.editLoadout")
          }}</span>
        </Btn>
      </template>

      <template #edit>
        <FormInput
          v-model="editForm.name"
          name="edit-loadout-name"
          :placeholder="t('labels.loadout.namePlaceholder')"
          :no-label="true"
          class="loadouts-page__edit-name"
        />
        <FormInput
          v-if="editingLink"
          v-model="editForm.url"
          name="edit-loadout-url"
          :placeholder="t('labels.loadout.urlPlaceholder')"
          :no-label="true"
          class="loadouts-page__edit-url"
        />
      </template>
    </InlineEditableList>

    <section
      v-if="systemLoadouts.length"
      class="loadouts-page__system"
      data-test="loadouts-system"
    >
      <h2 class="loadouts-page__system-title">
        {{ t("labels.loadout.system") }}
      </h2>
      <InlineEditableList
        empty-name="loadouts"
        :items="systemLoadouts"
        hide-edit
        hide-destroy
      >
        <template #display="{ item }">
          <div class="loadouts-page__item-display">
            <router-link
              :to="loadoutPage(item)"
              class="loadouts-page__item-name"
              :data-test="`loadout-page-${item.id}`"
            >
              {{ item.name }}
            </router-link>
            <LoadoutPaint v-if="item.paint" :paint="item.paint" />
            <div class="loadouts-page__item-badges">
              <Pill
                v-if="item.active"
                :variant="PillVariantsEnum.SUCCESS"
                uppercase
                :data-test="`loadout-active-${item.id}`"
              >
                {{ t("labels.loadout.active") }}
              </Pill>
            </div>
            <LoadoutContracts :loadout="item" />
          </div>
        </template>

        <template #actions="{ item, mobile }">
          <component :is="mobile ? BtnDropdown : BtnGroup">
            <Btn
              v-for="action in systemActions(item)"
              :key="action.key"
              v-tooltip="action.label"
              :aria-label="action.label"
              :disabled="action.disabled"
              :to="action.to"
              :data-test="`loadout-${action.key}-${item.id}`"
              @click="action.run?.()"
            >
              <i :class="action.icon" />
              <span v-if="mobile">{{ action.label }}</span>
            </Btn>
          </component>
        </template>
      </InlineEditableList>
    </section>

    <template #side>
      <span
        v-tooltip="
          flightReady ? undefined : t('labels.vehicleLoadout.notFlightReady')
        "
        class="loadouts-page__add-wrapper"
      >
        <!-- A link is one of the ways a new loadout starts, from the editor. -->
        <Btn
          class="loadouts-page__add"
          :disabled="!flightReady"
          data-test="loadouts-new-fleetyards"
          @click="newFleetyardsLoadout"
        >
          <i class="fa-duotone fa-screwdriver-wrench" />
          {{ t("actions.vehicleLoadout.newLoadout") }}
        </Btn>
      </span>
      <p
        v-if="vehicle.model"
        class="loadouts-page__shared-hint"
        data-test="loadouts-shared-hint"
      >
        {{
          t("labels.vehicleLoadout.sharedByModel", {
            model: vehicle.model.name,
          })
        }}
      </p>
    </template>
  </VehicleTabLayout>
</template>

<style lang="scss" scoped>
.loadouts-page {
  &__add {
    width: 100%;

    & + & {
      margin-top: 8px;
    }
  }

  // Holds the tooltip a disabled button cannot, and the button's full width.
  &__add-wrapper {
    display: block;
  }

  &__system {
    margin-top: 28px;
  }

  &__system-title {
    margin: 0 0 12px;
    font-size: 1rem;
  }

  &__shared-hint {
    margin: 12px 0 0;
    color: var(--color-text-dim);
    font-size: 0.85rem;
  }

  &__item-display {
    display: flex;
    flex-wrap: wrap;
    align-items: center;
    gap: 10px;
    flex: 1;
    min-width: 0;
  }

  &__item-name {
    min-width: 0;
    overflow: hidden;
    font-weight: 600;
    white-space: nowrap;
    text-overflow: ellipsis;
  }

  // The active loadout's switch, held on and in the colour of its badge.
  &__activate--active i {
    color: var(--color-success, #{$success});
  }

  // What kind of loadout it is and how it stands, at the row's far end.
  &__item-badges {
    display: flex;
    flex-wrap: wrap;
    justify-content: flex-end;
    gap: 6px;
    margin-inline-start: auto;
  }

  &__edit-name {
    flex: 1 !important;
  }

  &__edit-url {
    flex: 2 !important;
  }
}
</style>
