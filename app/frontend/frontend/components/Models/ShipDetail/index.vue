<script lang="ts">
export default {
  name: "ShipDetail",
};
</script>

<script lang="ts" setup>
import {
  type CargoHold,
  FeatureFlagName,
  type ModelExtended,
  type ModelModule,
} from "@/services/fyApi";
import Btn from "@/shared/components/base/Btn/index.vue";
import BtnGroup from "@/shared/components/base/BtnGroup/index.vue";
import LazyImage from "@/shared/components/LazyImage/index.vue";
import BetaBadge from "@/shared/components/BetaBadge/index.vue";
import Hardpoints from "@/frontend/components/Models/Hardpoints/index.vue";
import OwnersList from "@/frontend/components/Models/OwnersList/index.vue";
import ReferralHint from "@/frontend/components/ReferralHint/index.vue";
import ViewInArBtn from "@/frontend/components/Models/ViewInArBtn/index.vue";
import ModelLoadoutHolo from "@/frontend/components/Models/LoadoutHolo/index.vue";
import ModelHoloPaintMenu from "@/frontend/components/Models/HoloPaintMenu/index.vue";
import ShipDetailHeader from "./Header/index.vue";
import ShipDetailActions from "./Actions/index.vue";
import ShipDetailLoadouts from "./Loadouts/index.vue";
import ShipDetailFitting from "./Fitting/index.vue";
import ShipDetailFigureStrip from "./FigureStrip/index.vue";
import ShipDetailBlueprint from "./Blueprint/index.vue";
import { VehicleLoadoutTabsEnum } from "@/frontend/components/Vehicles/LoadoutModal/types";
import { useAppliedLoadout } from "@/frontend/composables/useAppliedLoadout";
import { useShipLoadoutEditor } from "@/frontend/composables/useShipLoadoutEditor";
import type { EquippedModules } from "@/frontend/composables/useEquippedHardpoints";
import type { SystemLoadout } from "@/frontend/composables/useSystemLoadouts";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { useShipArrival } from "@/frontend/composables/useShipArrival";
import { useFeatures } from "@/frontend/composables/useFeatures";
import { useModelHolo } from "@/frontend/composables/useModelHolo";
import { useLoadoutHolo } from "@/frontend/composables/useLoadoutHolo";
import {
  ModelStateEnum,
  ModelViewEnum,
  modelStateView,
  useModelStates,
} from "@/frontend/composables/useModelStates";
import { useModelsStore } from "@/frontend/stores/models";
import { useSessionStore } from "@/frontend/stores/session";
import { useI18n } from "@/shared/composables/useI18n";
import { useComlink } from "@/shared/composables/useComlink";
import { useMobile } from "@/shared/composables/useMobile";
import { useLowPowerDevice } from "@/shared/composables/useLowPowerDevice";
import { useWebpCheck } from "@/shared/composables/useWebpCheck";
import { LOW_POWER_HOLO_SIZE_LIMIT } from "@/shared/components/HoloViewer/limits";
import {
  LOADOUT_ELEVATION,
  STAGE_AZIMUTH,
  STAGE_FRAMING_AZIMUTH,
} from "@/shared/components/HoloViewer/stagePose";
import { storeToRefs } from "pinia";
import { useResizeObserver } from "@vueuse/core";
import fallbackImageJpg from "@/images/fallback/store_image.jpg";
import fallbackImage from "@/images/fallback/store_image.webp";
import adiIcon from "@/images/adi_icon.png";

const HoloViewer = defineAsyncComponent(
  () => import("@/shared/components/HoloViewer/index.vue"),
);

interface Props {
  model: ModelExtended;
  cargoHolds?: CargoHold[];
  shareTitle?: string;
}

const props = withDefaults(defineProps<Props>(), {
  cargoHolds: () => [],
  shareTitle: "",
});

const { t } = useI18n();

const route = useRoute();

const sessionStore = useSessionStore();

const mobile = useMobile();

const lowPower = useLowPowerDevice();

const modelsStore = useModelsStore();

const { modelState } = storeToRefs(modelsStore);

const { availableStates, resolveState } = useModelStates(() => props.model);

const activeState = computed(() => resolveState(modelState.value));

const setModelState = (state: ModelStateEnum) => {
  modelsStore.setModelState(state);
};

// The loadout the page shows the ship with, in place of the stock one.
const appliedLoadout = ref<SystemLoadout>();

const {
  ship,
  slots: appliedSlots,
  fitting,
  changed,
  crafted,
  changesFromStock,
  loading: appliedLoading,
  failed: appliedFailed,
} = useAppliedLoadout(() => props.model, appliedLoadout);

const shownCargoHolds = computed(() =>
  fitting.value ? (ship.value.cargoHolds ?? []) : props.cargoHolds,
);

const equippedModules = inject<Ref<EquippedModules>>(
  "equippedModules",
  ref({}),
);

const setEquippedModule = inject<
  (slotId: string, mod: ModelModule | null) => void
>("setEquippedModule", () => {});

const pickedModules = computed(() =>
  Object.values(equippedModules.value).filter((mod) => mod !== null),
);

const clearPickedModules = () => {
  Object.keys(equippedModules.value).forEach((slotId) =>
    setEquippedModule(slotId, null),
  );
};

const showStock = () => {
  appliedLoadout.value = undefined;
  clearPickedModules();
};

watch(appliedLoadout, (loadout) => {
  if (loadout) clearPickedModules();
});

watch(() => props.model.slug, showStock);

const { displayAlert } = useAppNotifications();

watch(appliedFailed, (failed) => {
  if (!failed) return;

  appliedLoadout.value = undefined;
  displayAlert({ text: t("messages.vehicleLoadout.notLoaded") });
});

const { openEditor } = useShipLoadoutEditor(() => props.model);

const editFitting = () => {
  const loadout = appliedLoadout.value;

  if (loadout?.system) openEditor({ basedOn: loadout });
  else if (loadout) openEditor({ loadoutId: loadout.id });
  else {
    openEditor({
      tab: VehicleLoadoutTabsEnum.MODULES,
      draft: {
        fittedModules: Object.fromEntries(
          pickedModules.value.flatMap((mod) =>
            mod.slot ? [[mod.slot, mod.id]] : [],
          ),
        ),
        fittedComponents: {},
        craftedComponents: {},
      },
    });
  }
};

const { isFeatureEnabled } = useFeatures();

const holoAvailable = computed(
  () => !mobile.value || isFeatureEnabled(FeatureFlagName.HOLO_PHONE),
);

// The stage shows the 3D model while the reader has it on, a still otherwise.
// A phone's stage is a picture only: its 3D model opens full screen.
const holoOn = ref(true);

const holoOpen = computed(
  () => holoOn.value && holoAvailable.value && !mobile.value,
);

const {
  texturedHolo,
  texturedHoloAvailable,
  toggleTexturedHolo,
  holoPaints,
  holoPaintId,
  holoModel,
} = useModelHolo(() => props.model, activeState, {
  textured: route.query.textured === "1",
  paintId:
    typeof route.query.paint === "string" ? route.query.paint : undefined,
});

// The holo follows the loadout's paint, and keeps one the reader picked since.
watch(
  () => appliedLoadout.value?.paint?.id,
  (paintId, previous) => {
    if (paintId || holoPaintId.value === previous) holoPaintId.value = paintId;
  },
);

const {
  loadoutHolo,
  loadoutHoloAvailable,
  loadoutHoloShown,
  toggleLoadoutHolo,
} = useLoadoutHolo(() => props.model.slug, holoOpen, texturedHolo);

const loadoutHoloViewer = ref<InstanceType<typeof ModelLoadoutHolo>>();

// A device that would struggle with the holo starts on a still and loads the
// model only when asked.
const holoByDefault = computed(
  () =>
    !!holoModel.value &&
    holoAvailable.value &&
    !(
      lowPower.value && (holoModel.value.size ?? 0) > LOW_POWER_HOLO_SIZE_LIMIT
    ),
);

const { supported: webpSupported } = useWebpCheck();

const storeImage = computed(() => {
  const image = props.model.media.storeImage;
  const url = mobile.value
    ? (image?.mediumUrl ?? image?.largeUrl)
    : image?.largeUrl;

  if (url) return url;

  return webpSupported.value ? fallbackImage : fallbackImageJpg;
});

const angledImage = computed(() => {
  const { colored, regular } = modelStateView(
    props.model,
    activeState.value,
    ModelViewEnum.ANGLED,
  );

  return colored?.largeUrl ?? regular?.largeUrl;
});

const holoOffered = computed(() => !!holoModel.value && holoAvailable.value);

// With the 3D model off, a ship that has one shows its store image; one without
// shows its angled view where it has one. A phone's hero shows the store image
// wherever there is one.
const angledStill = computed(() =>
  mobile.value ? !props.model.media.storeImage : !holoModel.value,
);

const still = computed(() =>
  angledStill.value && angledImage.value
    ? { url: angledImage.value, angled: true }
    : { url: storeImage.value, angled: false },
);

const comlink = useComlink();

const openHoloModal = () => {
  if (!holoModel.value) return;

  comlink.emit("open-modal", {
    component: () => import("@/frontend/components/Models/HoloModal/index.vue"),
    fullscreen: true,
    props: {
      model: props.model,
      textured: !!holoModel.value.textured,
      paintId: holoPaintId.value,
    },
  });
};

const toggleHolo = () => {
  if (mobile.value) {
    openHoloModal();
    return;
  }

  holoOn.value = !holoOn.value;
};

// A new ship starts with the 3D model where the device takes it; a state switch
// keeps the reader's choice.
watch(
  () => props.model.slug,
  () => {
    holoOn.value = holoByDefault.value;
  },
  { immediate: true },
);

const { arrival } = useShipArrival();

// The ship whose 3D model or still has come up on the stage.
const shownSlug = ref<string>();

// The card's picture holds the stage until then.
const arrivalPicture = computed(() =>
  shownSlug.value !== props.model.slug &&
  arrival.value?.model.slug === props.model.slug
    ? arrival.value?.picture
    : undefined,
);

// Whether the blueprint is drawn, which carries the state switch otherwise.
const blueprintDrawn = ref(false);

const stageStatesShown = computed(
  () =>
    availableStates.value.length > 1 &&
    (holoOpen.value || !blueprintDrawn.value),
);

const fullscreenRoute = computed(() => ({
  name: "ship-viewer",
  params: { slug: props.model.slug },
  query: holoModel.value?.textured
    ? { textured: "1", paint: holoPaintId.value }
    : undefined,
}));

const paintsOffered = computed(
  () =>
    holoOpen.value &&
    texturedHoloAvailable.value &&
    texturedHolo.value &&
    holoPaints.value.length > 0,
);

const adiMap = computed(() => {
  if (!props.model.adiMap || !props.model.scIdentifier) return undefined;

  return `https://maps.adi.sc/?ship=${props.model.scIdentifier}`;
});

// Quick Look converts the holo shown on the page, so the stage gives it up
// meanwhile and takes it back after.
const holoBeforeQuickLook = ref<boolean>();

const openingQuickLook = () => {
  holoBeforeQuickLook.value = holoOn.value;
  holoOn.value = false;
};

const closedQuickLook = () => {
  if (holoBeforeQuickLook.value !== undefined) {
    holoOn.value = holoBeforeQuickLook.value;
  }
  holoBeforeQuickLook.value = undefined;
};

const ownersVisible = computed(() => sessionStore.isAuthenticated);

const advanced = computed(() => modelsStore.shipMetricsAdvanced);

const PERFORMANCE_TARGET = "ship-detail-performance";

const GROUPS_TARGET = "ship-detail-hardpoint-groups";

// Whether the hardpoints' summary figures are on the page, which carry the
// holds and services the stage strip then leaves out.
const summaryShown = ref(false);

// The strip wraps to a second row on narrower stages, so the controls above it
// follow its measured height.
const figures = ref<InstanceType<typeof ShipDetailFigureStrip>>();
const figuresHeight = ref(0);

useResizeObserver(
  () => figures.value?.$el as HTMLElement | undefined,
  (entries) => {
    figuresHeight.value = Math.ceil(
      entries[0]?.borderBoxSize?.[0]?.blockSize ??
        entries[0]?.contentRect.height ??
        0,
    );
  },
);
</script>

<template>
  <div
    class="ship-detail"
    :class="{ 'ship-detail--advanced': advanced }"
    :style="{ '--ship-detail-figures-height': `${figuresHeight}px` }"
    data-test="ship-detail"
  >
    <div class="ship-detail__hero">
      <div class="ship-detail__stage" data-test="ship-detail-stage">
        <!-- Both open on the ship from ahead on its port side, as its angled
             render shows it, at the zoom a side-on start gives. They place
             themselves: a position set here would override full screen's. -->
        <Transition name="ship-detail-arrival">
          <img
            v-if="arrivalPicture && holoOpen && (loadoutHoloShown || holoModel)"
            :src="arrivalPicture"
            alt=""
            class="ship-detail__visual ship-detail__arrival"
            data-test="ship-detail-arrival-picture"
          />
        </Transition>
        <ModelLoadoutHolo
          v-if="holoOpen && loadoutHoloShown"
          ref="loadoutHoloViewer"
          :model-slug="model.slug"
          :slots="appliedSlots"
          :state="activeState"
          :azimuth="STAGE_AZIMUTH"
          :framing-azimuth="STAGE_FRAMING_AZIMUTH"
          :orbit-elevation="LOADOUT_ELEVATION"
          @loaded="shownSlug = model.slug"
          @unavailable="loadoutHolo = false"
        />
        <HoloViewer
          v-else-if="holoOpen && holoModel"
          :models="[holoModel]"
          :azimuth="STAGE_AZIMUTH"
          :framing-azimuth="STAGE_FRAMING_AZIMUTH"
          @loaded="shownSlug = model.slug"
          @unavailable="shownSlug = model.slug"
        />
        <LazyImage
          v-else
          :src="still.url"
          class="ship-detail__visual ship-detail__still"
          :class="{ 'ship-detail__still--angled': still.angled }"
          @loaded="shownSlug = model.slug"
        >
          <!-- Over the still, which fades in from its own dark ground. -->
          <Transition name="ship-detail-arrival">
            <img
              v-if="arrivalPicture"
              :src="arrivalPicture"
              alt=""
              class="ship-detail__visual ship-detail__arrival"
              data-test="ship-detail-arrival-picture"
            />
          </Transition>
        </LazyImage>

        <Btn
          v-if="holoOffered"
          :active="holoOpen"
          :aria-pressed="mobile ? undefined : holoOn"
          class="ship-detail__holo-toggle"
          data-test="ship-detail-holo-toggle"
          @click="toggleHolo"
        >
          <i class="fa-duotone fa-cube" />
          {{ t("labels.3dView") }}
          <BetaBadge
            v-if="mobile"
            :feature="FeatureFlagName.HOLO_PHONE"
            in-control
          />
        </Btn>

        <div class="ship-detail__controls">
          <BtnGroup>
            <template v-if="holoOpen">
              <Btn
                v-if="loadoutHoloShown"
                v-tooltip="t('actions.vehicleOverview.fullscreenHolo')"
                :aria-label="t('actions.vehicleOverview.fullscreenHolo')"
                @click="loadoutHoloViewer?.enableFullscreen()"
              >
                <i class="fa-light fa-expand" />
              </Btn>
              <Btn
                v-else
                v-tooltip="t('actions.vehicleOverview.fullscreenHolo')"
                :to="fullscreenRoute"
                :aria-label="t('actions.vehicleOverview.fullscreenHolo')"
              >
                <i class="fa-light fa-expand" />
              </Btn>
              <Btn
                v-if="texturedHoloAvailable"
                v-tooltip="t('labels.texturedHolo')"
                :active="texturedHolo"
                :aria-label="t('labels.texturedHolo')"
                data-test="model-holo-textured"
                @click="toggleTexturedHolo"
              >
                <i class="fa-duotone fa-palette" />
                <BetaBadge
                  :feature="FeatureFlagName.HOLO_TEXTURED"
                  in-control
                  compact
                />
              </Btn>
              <Btn
                v-if="loadoutHoloAvailable"
                v-tooltip="t('labels.loadoutHolo')"
                :active="loadoutHoloShown"
                :aria-label="t('labels.loadoutHolo')"
                :aria-pressed="loadoutHoloShown"
                data-test="model-holo-loadout"
                @click="toggleLoadoutHolo"
              >
                <i class="fa-duotone fa-crosshairs" />
              </Btn>
            </template>
            <ViewInArBtn
              v-if="holoAvailable && holoModel"
              :model="model"
              :active="holoOpen"
              :displayed-holo-url="holoModel?.path"
              @quick-look="openingQuickLook"
              @quick-look-end="closedQuickLook"
            />
            <Btn v-if="adiMap" :href="adiMap">
              <img :src="adiIcon" class="ship-detail__adi" alt="" />
              {{ t("labels.3dMap") }}
            </Btn>
          </BtnGroup>

          <ModelHoloPaintMenu
            v-if="paintsOffered"
            v-model="holoPaintId"
            :paints="holoPaints"
            data-test="model-holo-paint"
          />

          <!-- The pose the model is drawn in, beside it while it is in 3D, and
               here too where no blueprint carries the switch. -->
          <BtnGroup
            v-if="stageStatesShown"
            segmented
            data-test="ship-detail-stage-states"
          >
            <Btn
              v-for="state in availableStates"
              :key="state"
              :active="activeState === state"
              :data-test="`ship-detail-stage-state-${state}`"
              @click="setModelState(state)"
            >
              {{ t(`labels.model.state.${state}`) }}
            </Btn>
          </BtnGroup>
        </div>
      </div>

      <ShipDetailFigureStrip
        ref="figures"
        :model="ship"
        :state="activeState"
        :summarized="summaryShown"
        class="ship-detail__figures"
      />

      <ShipDetailBlueprint
        :model="model"
        :state="activeState"
        :states="availableStates"
        class="ship-detail__blueprint"
        @update:state="setModelState"
        @update:drawn="blueprintDrawn = $event"
      />
    </div>

    <div class="ship-detail__rail">
      <div class="ship-detail__side">
        <ShipDetailHeader :model="model" class="ship-detail__header" />
        <ShipDetailActions
          :model="model"
          :share-title="shareTitle"
          class="ship-detail__actions"
        />
        <div :id="PERFORMANCE_TARGET" class="ship-detail__performance">
          <ShipDetailFitting
            v-if="appliedLoadout || pickedModules.length"
            :loadout="appliedLoadout"
            :modules="pickedModules"
            :changes="changesFromStock"
            :loading="appliedLoading"
            class="ship-detail__fitting"
            @edit="editFitting"
            @reset="showStock"
          />
        </div>
        <OwnersList
          v-if="ownersVisible"
          :model="model"
          class="ship-detail__owners"
        />
        <ReferralHint
          v-if="!sessionStore.isAuthenticated"
          class="ship-detail__referral"
        />
      </div>
      <Hardpoints
        :model="ship"
        :cargo-holds="shownCargoHolds"
        :fitting="fitting"
        :changed="fitting && changed"
        :crafted="fitting && crafted"
        :loadout-id="fitting && appliedLoadout?.id"
        :summary-target="`#${PERFORMANCE_TARGET}`"
        :groups-target="`#${GROUPS_TARGET}`"
        crew-positions
        inventory
        landing-services
        @update:summary-shown="summaryShown = $event"
        class="ship-detail__hardpoints"
      >
        <template #toolbar>
          <ShipDetailLoadouts v-model:applied="appliedLoadout" :model="model" />
        </template>
      </Hardpoints>
    </div>

    <div :id="GROUPS_TARGET" class="ship-detail__groups" />
  </div>
</template>

<style lang="scss" scoped>
@import "index";
</style>
