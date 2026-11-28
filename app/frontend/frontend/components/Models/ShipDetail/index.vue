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
} from "@/services/fyApi";
import Btn from "@/shared/components/base/Btn/index.vue";
import BtnGroup from "@/shared/components/base/BtnGroup/index.vue";
import LazyImage from "@/shared/components/LazyImage/index.vue";
import BetaBadge from "@/shared/components/BetaBadge/index.vue";
import Hardpoints from "@/frontend/components/Models/Hardpoints/index.vue";
import CrewPositions from "@/frontend/components/Models/CrewPositions/index.vue";
import OwnersList from "@/frontend/components/Models/OwnersList/index.vue";
import ReferralHint from "@/frontend/components/ReferralHint/index.vue";
import ViewInArBtn from "@/frontend/components/Models/ViewInArBtn/index.vue";
import ModelLoadoutHolo from "@/frontend/components/Models/LoadoutHolo/index.vue";
import ModelHoloPaintMenu from "@/frontend/components/Models/HoloPaintMenu/index.vue";
import ShipDetailHeader from "./Header/index.vue";
import ShipDetailActions from "./Actions/index.vue";
import ShipDetailFigureStrip from "./FigureStrip/index.vue";
import ShipDetailServices from "./Services/index.vue";
import ShipDetailBlueprint from "./Blueprint/index.vue";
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
import { useMobile } from "@/shared/composables/useMobile";
import { useLowPowerDevice } from "@/shared/composables/useLowPowerDevice";
import { useWebpCheck } from "@/shared/composables/useWebpCheck";
import { LOW_POWER_HOLO_SIZE_LIMIT } from "@/shared/components/HoloViewer/limits";
import { storeToRefs } from "pinia";
import { useResizeObserver } from "@vueuse/core";
import fallbackImageJpg from "@/images/fallback/store_image.jpg";
import fallbackImage from "@/images/fallback/store_image.webp";
import adiIcon from "@/images/adi_icon.png";

const HoloViewer = defineAsyncComponent(
  () => import("@/shared/components/HoloViewer/index.vue"),
);

type Props = {
  model: ModelExtended;
  cargoHolds?: CargoHold[];
  shareTitle?: string;
};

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

const { isFeatureEnabled } = useFeatures();

const holoAvailable = computed(
  () => !mobile.value || isFeatureEnabled(FeatureFlagName.HOLO_PHONE),
);

// What the stage shows: the 3D model for a ship that has one, a still for one
// that has not. The reader can switch to the store image either way.
type StageView = "holo" | "angled" | "store";

const stageView = ref<StageView>("holo");

const holoOpen = computed(
  () => stageView.value === "holo" && holoAvailable.value,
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

  return webpSupported ? fallbackImage : fallbackImageJpg;
});

const angledImage = computed(() => {
  const { colored, regular } = modelStateView(
    props.model,
    activeState.value,
    ModelViewEnum.ANGLED,
  );

  return colored?.largeUrl ?? regular?.largeUrl;
});

// The 3D model where there is one; the angled still wherever the stage starts
// on it, so it can be picked again; the store image always.
const stageViews = computed<StageView[]>(() => {
  const views: StageView[] = [];

  if (holoModel.value && holoAvailable.value) views.push("holo");
  if (angledImage.value && !holoByDefault.value) views.push("angled");
  views.push("store");

  return views;
});

const defaultStageView = (): StageView => {
  if (holoByDefault.value) return "holo";

  return angledImage.value ? "angled" : "store";
};

// A new ship starts on its default; a state switch keeps the reader's pick
// unless the new state has nothing to show for it.
watch(
  () => props.model.slug,
  () => {
    stageView.value = defaultStageView();
  },
  { immediate: true },
);

watch(stageViews, (views) => {
  if (!views.includes(stageView.value)) stageView.value = defaultStageView();
});

const stageViewLabel = (view: StageView) =>
  view === "holo" ? t("labels.3dView") : t(`labels.shipDetail.views.${view}`);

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
const viewBeforeQuickLook = ref<StageView>();

const openingQuickLook = () => {
  viewBeforeQuickLook.value = stageView.value;
  stageView.value = "store";
};

const closedQuickLook = () => {
  if (viewBeforeQuickLook.value) stageView.value = viewBeforeQuickLook.value;
  viewBeforeQuickLook.value = undefined;
};

const ownersVisible = computed(() => sessionStore.isAuthenticated);

const advanced = computed(() => modelsStore.shipMetricsAdvanced);

const PERFORMANCE_TARGET = "ship-detail-performance";

// Where the stage's 3D model starts, in the viewer's degrees from +Z: ahead on
// the port side, the direction of the ship's angled render. The viewer's own
// default, side on, is what it is framed from.
const STAGE_AZIMUTH = -135;
const SIDE_AZIMUTH = -90;

// The loadout holo also looks down on the ship, as its angled render does, so
// the parts on its back show; raised along the orbit, it keeps its zoom.
const LOADOUT_ELEVATION = 35;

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
             render shows it, at the zoom a side-on start gives. -->
        <ModelLoadoutHolo
          v-if="holoOpen && loadoutHoloShown"
          ref="loadoutHoloViewer"
          :model-slug="model.slug"
          :azimuth="STAGE_AZIMUTH"
          :framing-azimuth="SIDE_AZIMUTH"
          :orbit-elevation="LOADOUT_ELEVATION"
          class="ship-detail__visual"
          @unavailable="loadoutHolo = false"
        />
        <HoloViewer
          v-else-if="holoOpen && holoModel"
          :models="[holoModel]"
          :azimuth="STAGE_AZIMUTH"
          :framing-azimuth="SIDE_AZIMUTH"
          class="ship-detail__visual"
        />
        <LazyImage
          v-else-if="stageView === 'angled' && angledImage"
          :src="angledImage"
          class="ship-detail__visual ship-detail__still ship-detail__still--angled"
        />
        <LazyImage
          v-else
          :src="storeImage"
          class="ship-detail__visual ship-detail__still"
        />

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

          <BtnGroup
            v-if="stageViews.length > 1"
            segmented
            data-test="ship-detail-stage-views"
          >
            <Btn
              v-for="view in stageViews"
              :key="view"
              :active="stageView === view"
              :data-test="`ship-detail-stage-view-${view}`"
              @click="stageView = view"
            >
              {{ stageViewLabel(view) }}
              <BetaBadge
                v-if="view === 'holo' && mobile"
                :feature="FeatureFlagName.HOLO_PHONE"
                in-control
              />
            </Btn>
          </BtnGroup>

          <BtnGroup
            v-if="availableStates.length > 1"
            segmented
            data-test="model-holo-states"
          >
            <Btn
              v-for="state in availableStates"
              :key="state"
              :active="activeState === state"
              :data-test="`model-holo-state-${state}`"
              @click="setModelState(state)"
            >
              {{ t(`labels.model.state.${state}`) }}
            </Btn>
          </BtnGroup>
        </div>
      </div>

      <ShipDetailHeader :model="model" class="ship-detail__header" />

      <ShipDetailActions
        :model="model"
        :share-title="shareTitle"
        class="ship-detail__actions"
      />

      <ShipDetailFigureStrip
        ref="figures"
        :model="model"
        :state="activeState"
        class="ship-detail__figures"
      />

      <ShipDetailBlueprint
        :model="model"
        :state="activeState"
        class="ship-detail__blueprint"
      />
    </div>

    <div class="ship-detail__rail">
      <div class="ship-detail__side">
        <div :id="PERFORMANCE_TARGET" class="ship-detail__performance" />
        <ShipDetailServices :model="model" class="ship-detail__services" />
        <OwnersList
          v-if="ownersVisible"
          :model="model"
          class="ship-detail__owners"
        />
        <CrewPositions :model="model" class="ship-detail__crew" />
        <ReferralHint
          v-if="!sessionStore.isAuthenticated"
          class="ship-detail__referral"
        />
      </div>
      <Hardpoints
        :model="model"
        :cargo-holds="cargoHolds"
        :summary-target="`#${PERFORMANCE_TARGET}`"
        class="ship-detail__hardpoints"
      />
    </div>
  </div>
</template>

<style lang="scss" scoped>
@import "index";
</style>
