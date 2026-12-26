<script lang="ts">
export default {
  name: "ShipDetailBlueprint",
};
</script>

<script lang="ts" setup>
import { useResizeObserver } from "@vueuse/core";
import { type MediaFile, type ModelExtended } from "@/services/fyApi";
import {
  ModelStateEnum,
  ModelViewEnum,
  modelStateMetrics,
  modelStateShowsRearViews,
  modelStateView,
} from "@/frontend/composables/useModelStates";
import { useI18n } from "@/shared/composables/useI18n";
import {
  COLUMN_GAP,
  END_GAP,
  ROW_GAP,
  type BlueprintViewKey,
  blueprintLayout,
  blueprintVariant,
  scaleBarMetres,
} from "./layout";
import Loader from "@/shared/components/Loader/index.vue";
import BlueprintView from "./View/index.vue";
import { useDrawIn } from "./useDrawIn";

interface Props {
  model: ModelExtended;
  state?: ModelStateEnum;
  // The height the views get in the band; a stack grows as tall as it needs.
  bandHeight?: number;
  // The states the ship has, to switch between where it has more than one.
  states?: ModelStateEnum[];
}

const props = withDefaults(defineProps<Props>(), {
  state: ModelStateEnum.FLIGHT,
  bandHeight: 346,
  states: () => [],
});

const emit = defineEmits<{
  "update:state": [state: ModelStateEnum];
  // Whether any view is drawn, so the page can carry the state switch itself
  // where none is.
  "update:drawn": [drawn: boolean];
}>();

const { t, toNumber } = useI18n();

const views = ref<HTMLElement>();
const viewsWidth = ref(0);

useResizeObserver(views, (entries) => {
  viewsWidth.value = entries[0]?.contentRect.width ?? 0;
});

const { drawing, waiting } = useDrawIn(views);

const variant = computed(() => blueprintVariant(viewsWidth.value));

const pickUrl = (colored?: MediaFile, regular?: MediaFile) =>
  colored?.largeUrl ?? regular?.largeUrl;

const viewUrlsFor = (state: ModelStateEnum) => {
  const url = (view: ModelViewEnum) => {
    const { colored, regular } = modelStateView(props.model, state, view);

    return pickUrl(colored, regular);
  };

  const urls: Partial<Record<BlueprintViewKey, string>> = {
    top: url(ModelViewEnum.TOP),
    side: url(ModelViewEnum.PORT),
    front: url(ModelViewEnum.FRONT),
  };

  if (modelStateShowsRearViews(props.model, state)) {
    urls.rear = url(ModelViewEnum.REAR);
  }

  return urls;
};

// The pose the views are drawn in. A new pose waits until its pictures have
// loaded, so the frames never take its sizes around the old pose's pictures.
const drawnState = ref(props.state);

// A picture that has not arrived by then is not waited on any longer: the pose
// is drawn and the picture comes in when it does.
const PRELOAD_TIMEOUT = 8000;

const preload = (url: string) => {
  const image = new Image();
  image.src = url;

  if (typeof image.decode !== "function") return Promise.resolve();

  return Promise.race([
    image.decode().catch(() => undefined),
    new Promise<void>((resolve) => {
      setTimeout(resolve, PRELOAD_TIMEOUT);
    }),
  ]);
};

watch(
  () => props.state,
  async (state) => {
    await Promise.all(
      Object.values(viewUrlsFor(state))
        .filter((url): url is string => !!url)
        .map(preload),
    );

    if (props.state === state) drawnState.value = state;
  },
);

watch(
  () => props.model.slug,
  () => {
    drawnState.value = props.state;
  },
);

const poseLoading = computed(() => props.state !== drawnState.value);

const metrics = computed(() =>
  modelStateMetrics(props.model, drawnState.value),
);

// What the views are drawn at: the fleetchart's own length and beam, which is
// what its pictures span.
const dimensions = computed(() => ({
  length: Number(metrics.value.fleetchartLength) || 0,
  beam: Number(metrics.value.fleetchartBeam) || 0,
  height: Number(metrics.value.height) || 0,
}));

const viewUrls = computed(() => viewUrlsFor(drawnState.value));

const viewKeys = computed(() =>
  (Object.keys(viewUrls.value) as BlueprintViewKey[]).filter(
    (key) => !!viewUrls.value[key],
  ),
);

const layout = computed(() =>
  blueprintLayout(dimensions.value, {
    variant: variant.value,
    width: viewsWidth.value,
    height: props.bandHeight,
    views: viewKeys.value,
  }),
);

const distance = (value?: number | string | null) =>
  String(toNumber(value || "", "distance"));

const lengthLabel = computed(
  () => `${t("model.length")} ${distance(metrics.value.length)}`,
);
const beamLabel = computed(
  () => `${t("model.beam")} ${distance(metrics.value.beam)}`,
);
const heightLabel = computed(() => distance(metrics.value.height));

interface DrawnView {
  key: BlueprintViewKey;
  url?: string;
  width: number;
  height: number;
  horizontal: string;
  vertical: string;
}

const drawnViews = computed<DrawnView[]>(() => {
  const { top, side, end } = layout.value;

  const urls = viewUrls.value;

  const list: DrawnView[] = [
    {
      key: "top",
      url: urls.top,
      ...top,
      horizontal: lengthLabel.value,
      vertical: beamLabel.value,
    },
    {
      key: "side",
      url: urls.side,
      ...side,
      horizontal: lengthLabel.value,
      vertical: heightLabel.value,
    },
    {
      key: "front",
      url: urls.front,
      ...end,
      horizontal: beamLabel.value,
      vertical: heightLabel.value,
    },
    {
      key: "rear",
      url: urls.rear,
      ...end,
      horizontal: beamLabel.value,
      vertical: heightLabel.value,
    },
  ];

  return list.filter((view) => !!view.url);
});

const viewByKey = (key: BlueprintViewKey) =>
  drawnViews.value.find((view) => view.key === key);

const isDrawn = (
  view: DrawnView | undefined,
): view is DrawnView & { url: string } => !!view?.url;

const columns = computed(() => layout.value.arrangement);

const scaleMetres = computed(() =>
  scaleBarMetres(layout.value.pxPerMetre, viewsWidth.value),
);

const scaleBarWidth = computed(() =>
  Math.round(scaleMetres.value * layout.value.pxPerMetre),
);

const scaleLabel = computed(() =>
  t("labels.shipDetail.scale", { distance: distance(scaleMetres.value) }),
);

// A ship can be drawn with pictures and the length and beam to scale them by;
// without a height its side and end views would have no size at all.
const drawable = computed(
  () =>
    dimensions.value.length > 0 &&
    dimensions.value.beam > 0 &&
    drawnViews.value.length > 0,
);

const hasViews = computed(() => drawable.value && layout.value.pxPerMetre > 0);

const isSized = (view: DrawnView) => view.width > 0 && view.height > 0;

watch(drawable, (drawn) => emit("update:drawn", drawn), { immediate: true });

const bandStyle = {
  "--blueprint-column-gap": `${COLUMN_GAP}px`,
  "--blueprint-row-gap": `${ROW_GAP}px`,
  "--blueprint-end-gap": `${END_GAP}px`,
};
</script>

<template>
  <section
    v-if="drawable"
    class="blueprint"
    :class="[
      `blueprint--${variant}`,
      {
        'blueprint--waiting': waiting,
        'blueprint--drawing': drawing,
      },
    ]"
    :style="bandStyle"
    data-test="ship-blueprint"
  >
    <header class="blueprint__head">
      <div class="blueprint__title">
        <span class="blueprint__label">
          {{ t("labels.shipDetail.blueprint") }}
        </span>
        <span
          class="blueprint__scale-bar"
          :style="{ width: `${scaleBarWidth}px` }"
          aria-hidden="true"
        />
        <span class="blueprint__caption">{{ scaleLabel }}</span>
      </div>
      <div
        v-if="states.length > 1"
        class="blueprint__states"
        role="radiogroup"
        :aria-label="t('labels.shipDetail.blueprint')"
        data-test="model-holo-states"
      >
        <button
          v-for="modelState in states"
          :key="modelState"
          type="button"
          role="radio"
          class="blueprint__state"
          :class="{ 'blueprint__state--on': state === modelState }"
          :aria-checked="state === modelState"
          :data-test="`model-holo-state-${modelState}`"
          @click="emit('update:state', modelState)"
        >
          {{ t(`labels.model.state.${modelState}`) }}
        </button>
      </div>
      <RouterLink
        :to="{ name: 'ship-views', params: { slug: model.slug } }"
        class="blueprint__link"
        data-test="ship-blueprint-views"
      >
        {{ t("nav.shipViews") }}
        <i class="fa-light fa-arrow-right" aria-hidden="true" />
      </RouterLink>
    </header>

    <div
      ref="views"
      class="blueprint__views"
      :class="{ 'blueprint__views--loading': poseLoading }"
      :aria-busy="poseLoading"
      data-test="ship-blueprint-drawing"
    >
      <Loader :loading="poseLoading" relative />
      <Transition name="blueprint-pose" mode="out-in">
        <div
          v-if="hasViews"
          :key="drawnState"
          class="blueprint__arrangement"
          data-test="ship-blueprint-arrangement"
        >
          <div
            v-for="(column, index) in columns"
            :key="index"
            class="blueprint__column"
          >
            <template v-for="group in column" :key="group.join()">
              <div class="blueprint__row">
                <BlueprintView
                  v-for="view in group
                    .map(viewByKey)
                    .filter(isDrawn)
                    .filter(isSized)"
                  :key="view.key"
                  :caption="t(`labels.shipDetail.views.${view.key}`)"
                  :url="view.url"
                  :alt="`${model.name} ${t(`labels.shipDetail.views.${view.key}`)}`"
                  :width="view.width"
                  :height="view.height"
                  :horizontal="view.horizontal"
                  :vertical="view.vertical"
                  :drawing="drawing"
                  :late="view.key !== 'top'"
                  :data-test="`ship-blueprint-view-${view.key}`"
                />
              </div>
            </template>
          </div>
        </div>
      </Transition>
    </div>
  </section>
</template>

<style lang="scss" scoped>
@import "index";
</style>
