<script lang="ts">
export default {
  name: "HangarVehicleLoadoutPage",
};
</script>

<script lang="ts" setup>
import AsyncData from "@/shared/components/AsyncData.vue";
import Empty from "@/shared/components/Empty/index.vue";
import Loader from "@/shared/components/Loader/index.vue";
import BreadCrumbs from "@/shared/components/BreadCrumbs/index.vue";
import { type Crumb } from "@/shared/components/BreadCrumbs/types";
import Heading from "@/shared/components/base/Heading/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import { BtnSizesEnum } from "@/shared/components/base/Btn/types";
import Hardpoints from "@/frontend/components/Models/Hardpoints/index.vue";
import LoadoutPaint from "@/frontend/components/Loadout/Paint/index.vue";
import LoadoutChanges from "@/frontend/components/Loadout/Changes/index.vue";
import CartAddLoadout from "@/frontend/components/Cart/AddLoadout/index.vue";
import { nonStockCartItems } from "@/frontend/utils/loadoutCartItems";
import LoadoutPreview from "@/frontend/components/Loadout/Preview/index.vue";
import { previewSlotsFromLoadout } from "@/frontend/utils/loadoutPreview";
import { VehicleLoadoutTabsEnum } from "@/frontend/components/Vehicles/LoadoutModal/types";
import { useLoadoutFitting } from "@/frontend/composables/useLoadoutFitting";
import { useVehicleModals } from "@/frontend/composables/useVehicleModals";
import { useLoadoutEditor } from "@/frontend/composables/useLoadoutEditor";
import { useSessionStore } from "@/frontend/stores/session";
import {
  vehicleIdentifierFromSegment,
  vehicleRoute,
} from "@/frontend/utils/vehicleSegment";
import { useI18n } from "@/shared/composables/useI18n";
import { useMetaInfo } from "@/shared/composables/useMetaInfo";
import {
  type Vehicle,
  VehicleLoadoutKindEnum,
  usePublicHangarVehicle,
  usePublicVehicleLoadout,
  usePublicVehicleLoadoutSlots,
  useModel,
  useShowVehicle,
  useUpdateVehicleLoadout,
  useVehicleLoadout,
  useVehicleLoadoutSlots,
  getVehicleLoadoutQueryKey,
  getVehicleLoadoutsQueryKey,
  type PowerPreset,
} from "@/services/fyApi";
import { useQueryClient } from "@tanstack/vue-query";
import { providePowerPresets } from "@/frontend/composables/usePowerPresets";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { firstErrorMessageFrom } from "@/shared/utils/ApiErrors";

const { t } = useI18n();

const route = useRoute();

const username = computed(() => String(route.params.username));

const identifier = computed(() => {
  const segment = String(route.params.segment ?? "");

  return vehicleIdentifierFromSegment(segment) ?? segment;
});

const loadoutId = computed(() => String(route.params.loadout));

// The owner reads their own ship; anyone else reads what its public hangar
// shows, a private one opened by its share link.
const sessionStore = useSessionStore();

const isOwner = computed(
  () =>
    sessionStore.currentUser?.username?.toLowerCase() ===
    username.value.toLowerCase(),
);

const publicParams = computed(() =>
  route.query.share ? { share: String(route.query.share) } : {},
);

const { data: ownVehicle, ...ownVehicleStatus } = useShowVehicle(identifier, {
  query: { enabled: isOwner },
});

const ownVehicleId = computed(() => ownVehicle.value?.id ?? "");

const { data: ownLoadout, ...ownLoadoutStatus } = useVehicleLoadout(
  ownVehicleId,
  loadoutId,
  { query: { enabled: () => isOwner.value && !!ownVehicle.value } },
);

const { data: ownSlots, isLoading: ownSlotsLoading } = useVehicleLoadoutSlots(
  ownVehicleId,
  loadoutId,
  {
    query: { enabled: () => isOwner.value && !!ownVehicle.value },
  },
);

const { data: publicVehicle, ...publicVehicleStatus } = usePublicHangarVehicle(
  username,
  identifier,
  publicParams,
  { query: { enabled: () => !isOwner.value } },
);

const { data: publicLoadout, ...publicLoadoutStatus } = usePublicVehicleLoadout(
  username,
  identifier,
  loadoutId,
  publicParams,
  {
    query: { enabled: () => !isOwner.value },
  },
);

const { data: publicSlots, isLoading: publicSlotsLoading } =
  usePublicVehicleLoadoutSlots(username, identifier, loadoutId, publicParams, {
    query: { enabled: () => !isOwner.value },
  });

const vehicle = computed(() =>
  isOwner.value ? ownVehicle.value : publicVehicle.value,
);

const loadout = computed(() =>
  isOwner.value ? ownLoadout.value : publicLoadout.value,
);

const queryClient = useQueryClient();

const presetsMutation = useUpdateVehicleLoadout();

const { displayAlert } = useAppNotifications();

// The whole list is written at once, as the loadout keeps it; the answer
// replaces the cached loadout so the planner shows what was stored.
const savePowerPresets = async (powerPresets: PowerPreset[]) => {
  try {
    const saved = await presetsMutation.mutateAsync({
      vehicleId: ownVehicleId.value,
      id: loadoutId.value,
      data: { powerPresets },
    });
    queryClient.setQueryData(
      getVehicleLoadoutQueryKey(ownVehicleId.value, loadoutId.value),
      saved,
    );
    void queryClient.invalidateQueries({
      queryKey: getVehicleLoadoutsQueryKey(ownVehicleId.value),
    });
    return true;
  } catch (error) {
    displayAlert({
      text: [t("messages.vehicleLoadout.failure"), firstErrorMessageFrom(error)]
        .filter(Boolean)
        .join(": "),
    });
    return false;
  }
};

providePowerPresets({
  presets: () => loadout.value?.powerPresets,
  editable: () => isOwner.value && !loadout.value?.system,
  saving: () => presetsMutation.isPending.value,
  save: savePowerPresets,
});

const vehicleStatus = computed(() =>
  isOwner.value ? ownVehicleStatus : publicVehicleStatus,
);

const router = useRouter();

// A linked loadout lives on the site it links to and has no fitting here; the
// public endpoint does not serve one, so the owner goes back to the list too.
watch(
  ownLoadout,
  (current) => {
    if (!current || current.kind === VehicleLoadoutKindEnum.FLEETYARDS) return;
    if (!ownVehicle.value) return;

    void router.replace(
      vehicleRoute("hangar-vehicle-loadouts", ownVehicle.value, username.value),
    );
  },
  { immediate: true },
);

const loadoutStatus = computed(() =>
  isOwner.value ? ownLoadoutStatus : publicLoadoutStatus,
);

// The full model, as the ship page has it, for the hardpoints' figures.
const { data: model, isLoading: modelLoading } = useModel(
  () => vehicle.value?.model.slug ?? "",
  {
    query: { enabled: () => !!vehicle.value },
  },
);

const loadoutSlots = computed(() =>
  isOwner.value ? ownSlots.value : publicSlots.value,
);

const previewSlots = computed(() =>
  loadoutSlots.value ? previewSlotsFromLoadout(loadoutSlots.value) : undefined,
);

// Without a holo of the fitting, the ship's angled render stands in for it.
const previewShown = ref(false);

const preview = ref<InstanceType<typeof LoadoutPreview>>();

const angledImage = computed(() => {
  const media = model.value?.media;
  const file =
    loadout.value?.paint?.storeImage ||
    media?.angledViewColored ||
    media?.angledView;

  return file ? file.mediumUrl || file.url : undefined;
});

const {
  hardpoints,
  changed,
  crafted,
  changesFromStock,
  fittedModules,
  loading: fittingLoading,
} = useLoadoutFitting({
  model,
  loadoutSlots: () => loadoutSlots.value,
  items: () => loadout.value?.items,
});

// Until the slot tree and the hull's slots and hardpoints are all in, a
// fitting would read as the stock ship.
const fittingPending = computed(
  () =>
    modelLoading.value ||
    fittingLoading.value ||
    (isOwner.value ? ownSlotsLoading.value : publicSlotsLoading.value),
);

// The hull's holds and those of the modules the loadout fits, as the ship
// page adds up its equipped modules'.
const cargoHolds = computed(() => [
  ...(model.value?.cargoHolds ?? []),
  ...fittedModules.value.flatMap((mod) => mod.cargoHolds ?? []),
]);

const vehicleName = computed(
  () => vehicle.value?.name || vehicle.value?.model.name || "",
);

const { updateMetaInfo } = useMetaInfo();

watch(
  [loadout, vehicleName],
  () => {
    if (!loadout.value) return;

    updateMetaInfo({
      title: [loadout.value.name, vehicleName.value]
        .filter(Boolean)
        .join(" · "),
    });
  },
  { immediate: true },
);

const crumbs = computed<Crumb[]>(() => {
  if (!vehicle.value) return [];

  if (!isOwner.value) {
    return [
      {
        to: {
          name: "hangar-public",
          params: { username: username.value },
          query: publicParams.value,
        },
        label: username.value,
      },
    ];
  }

  return [
    { to: { name: "hangar" }, label: t("nav.hangar.index") },
    {
      to: vehicleRoute(
        "hangar-vehicle-loadouts",
        vehicle.value as Vehicle,
        username.value,
      ),
      label: vehicleName.value,
    },
  ];
});

const { loadoutEditorAvailable } = useLoadoutEditor();

const { openLoadoutModal } = useVehicleModals();

const editable = computed(
  () =>
    isOwner.value &&
    !!ownVehicle.value &&
    loadoutEditorAvailable(ownVehicle.value),
);

const edit = () => {
  if (!ownVehicle.value) return;

  openLoadoutModal(ownVehicle.value, {
    editable: true,
    ...(loadout.value?.system
      ? { basedOn: loadout.value }
      : { loadoutId: loadoutId.value }),
    tab: VehicleLoadoutTabsEnum.MODULES,
  });
};
</script>

<template>
  <BreadCrumbs :crumbs="crumbs" />

  <AsyncData :async-status="vehicleStatus">
    <template #resolved>
      <AsyncData :async-status="loadoutStatus">
        <template #resolved>
          <template v-if="vehicle && loadout">
            <div class="loadout-page__head">
              <Heading size="hero" hero inline-sub-heading>
                <template #default>
                  {{ loadout.name }}
                </template>
                <template #subHeading>
                  {{ vehicleName }}
                  <LoadoutPaint
                    v-if="loadout.paint"
                    :paint="loadout.paint"
                    class="loadout-page__paint"
                  />
                </template>
              </Heading>

              <!-- The render holds the place while the holo loads over it, and
                   stays where there is none. -->
              <div
                v-if="angledImage || previewSlots"
                class="loadout-page__visual"
              >
                <img
                  v-if="angledImage"
                  :src="angledImage"
                  :alt="vehicleName"
                  class="loadout-page__picture"
                  :class="{ 'loadout-page__picture--hidden': previewShown }"
                  data-test="vehicle-loadout-page-picture"
                />
                <div
                  v-if="!fittingPending && previewSlots"
                  class="loadout-page__holo"
                  :class="{ 'loadout-page__holo--shown': previewShown }"
                >
                  <LoadoutPreview
                    ref="preview"
                    :model-slug="vehicle.model.slug"
                    :slots="previewSlots"
                    variant="stage"
                    test-id="vehicle-loadout-page-preview"
                    @available="previewShown = $event"
                  />
                </div>
                <Btn
                  v-if="previewShown"
                  :size="BtnSizesEnum.SM"
                  :aria-label="t('actions.vehicleOverview.fullscreenHolo')"
                  v-tooltip="t('actions.vehicleOverview.fullscreenHolo')"
                  class="loadout-page__fullscreen"
                  data-test="vehicle-loadout-page-fullscreen"
                  @click="preview?.enableFullscreen()"
                >
                  <i class="fa-light fa-expand" />
                </Btn>
              </div>
            </div>

            <Teleport v-if="editable" to="#header-right">
              <Btn
                :size="BtnSizesEnum.MD"
                mobile-icon-only
                data-test="vehicle-loadout-page-edit"
                @click="edit"
              >
                <i class="fa-duotone fa-screwdriver-wrench" />
                {{
                  loadout.system
                    ? t("actions.vehicleLoadout.customize")
                    : t("actions.vehicleLoadout.editLoadout")
                }}
              </Btn>
            </Teleport>

            <Teleport v-if="!fittingPending" to="#header-right">
              <CartAddLoadout :items="nonStockCartItems(loadoutSlots)" />
            </Teleport>

            <Loader v-if="fittingPending" :loading="true" relative />

            <LoadoutChanges
              v-else-if="changesFromStock.length"
              :title="t('labels.vehicleLoadout.againstStock')"
              :figures="changesFromStock"
              test-id="vehicle-loadout-page-changes"
              class="loadout-page__changes"
            />

            <Hardpoints
              v-if="!fittingPending && model && hardpoints"
              :model="model"
              :fitting="hardpoints"
              :changed="changed"
              :crafted="crafted"
              :cargo-holds="cargoHolds"
              :loadout-id="loadoutId"
            />

            <Empty
              v-else-if="!fittingPending && model"
              variant="box"
              hide-actions
              data-test="vehicle-loadout-page-empty"
            >
              <template #info>
                <p>{{ t("labels.vehicleLoadout.noSlots") }}</p>
              </template>
            </Empty>
          </template>
        </template>
      </AsyncData>
    </template>
  </AsyncData>
</template>

<style lang="scss" scoped>
// The fitting's holo at the title's height, on the right, as the ship page
// has its own beside the description.
.loadout-page__head {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  justify-content: space-between;
  gap: 24px;
}

.loadout-page__paint {
  margin-inline-start: 12px;
}

.loadout-page__visual {
  position: relative;
  flex: none;
  width: min(640px, 100%);
  aspect-ratio: 16 / 9;
}

.loadout-page__fullscreen {
  position: absolute;
  top: 8px;
  right: 8px;
}

.loadout-page__picture,
.loadout-page__holo {
  position: absolute;
  inset: 0;
}

.loadout-page__picture {
  width: 100%;
  height: 100%;
  object-fit: contain;
}

// The render fades into the holo once the holo is in.
.loadout-page__picture,
.loadout-page__holo {
  transition: opacity 600ms ease;
}

.loadout-page__picture--hidden,
.loadout-page__holo {
  opacity: 0;
}

.loadout-page__holo--shown {
  opacity: 1;
}

.loadout-page__changes {
  margin-bottom: 24px;
}
</style>
