<script lang="ts">
export default {
  name: "ShipDetailBlueprint",
};
</script>

<script lang="ts" setup>
import { useResizeObserver } from "@vueuse/core";
import {
  type LoadoutSlot,
  type MediaFile,
  type ModelExtended,
  VehicleLoadoutKindEnum,
  useModelLoadoutPreview,
  useModelLoadoutSlots,
  useModelOwners,
  useVehicleLoadouts,
  useVehicleLoadoutSlots,
} from "@/services/fyApi";
import {
  ModelStateEnum,
  ModelViewEnum,
  modelStateMetrics,
  modelStateShowsRearViews,
  modelStateView,
} from "@/frontend/composables/useModelStates";
import { filedCategory } from "@/frontend/composables/useComponentFitting";
import {
  loadoutMounts,
  type PreviewSlot,
} from "@/frontend/utils/loadoutPreview";
import { useSessionStore } from "@/frontend/stores/session";
import { useI18n } from "@/shared/composables/useI18n";
import type { HoloModel } from "@/shared/components/HoloViewer/index.vue";
import type {
  BlueprintCaptures,
  BlueprintView as BlueprintViewKey,
} from "@/shared/components/HoloViewer/blueprint";
import {
  COLUMN_GAP,
  END_GAP,
  ROW_GAP,
  blueprintLayout,
  blueprintVariant,
} from "./layout";
import BlueprintView from "./View/index.vue";
import { slotPositions } from "./ports";
import {
  MARKER_KINDS,
  type MarkerKind,
  markedSlots,
  markerCounts,
} from "./markers";

type Props = {
  model: ModelExtended;
  state?: ModelStateEnum;
  // The height the views get in the band; a stack grows as tall as it needs.
  bandHeight?: number;
  // Whether the views may be rendered from the 3D model. A phone or a
  // low-powered device keeps the fleetchart images.
  renderable?: boolean;
};

const props = withDefaults(defineProps<Props>(), {
  state: ModelStateEnum.FLIGHT,
  bandHeight: 346,
  renderable: false,
});

const emit = defineEmits<{
  "update:highlighted": [ids: Set<string>];
}>();

const HoloViewer = defineAsyncComponent(
  () => import("@/shared/components/HoloViewer/index.vue"),
);

const { t, toNumber } = useI18n();

const views = ref<HTMLElement>();
const viewsWidth = ref(0);

useResizeObserver(views, (entries) => {
  viewsWidth.value = entries[0]?.contentRect.width ?? 0;
});

const variant = computed(() => blueprintVariant(viewsWidth.value));

const metrics = computed(() => modelStateMetrics(props.model, props.state));

const pickUrl = (colored?: MediaFile, regular?: MediaFile) =>
  colored?.largeUrl ?? regular?.largeUrl;

const fleetchartUrl = (view: ModelViewEnum) => {
  const { colored, regular } = modelStateView(props.model, props.state, view);

  return pickUrl(colored, regular);
};

const showsRear = computed(
  () =>
    modelStateShowsRearViews(props.model, props.state) &&
    !!fleetchartUrl(ModelViewEnum.REAR),
);

// The 3D route: the hull from the loadout preview, with the stock parts or a
// loadout from the reader's hangar mounted on it.
const { data: preview } = useModelLoadoutPreview(() => props.model.slug, {
  query: { enabled: () => props.renderable },
});

const hullUrl = computed(() =>
  props.renderable ? preview.value?.holoHull?.url : undefined,
);

const sessionStore = useSessionStore();

const { data: owners } = useModelOwners(() => props.model.slug, {
  query: {
    enabled: () => !!hullUrl.value && sessionStore.isAuthenticated,
  },
});

const ownVehicles = computed(() => owners.value?.vehicles ?? []);

const vehicleId = ref("");

watch(
  () => props.model.slug,
  () => {
    vehicleId.value = "";
  },
);

const { data: vehicleLoadouts } = useVehicleLoadouts(() => vehicleId.value, {
  query: { enabled: () => !!vehicleId.value },
});

// A link loadout lives on another site and has no slots here.
const vehicleLoadout = computed(() => {
  const loadouts = (vehicleLoadouts.value ?? []).filter(
    (loadout) => loadout.kind === VehicleLoadoutKindEnum.FLEETYARDS,
  );

  return loadouts.find((loadout) => loadout.active) ?? loadouts[0];
});

const { data: vehicleSlots } = useVehicleLoadoutSlots(
  () => vehicleId.value,
  () => vehicleLoadout.value?.id ?? "",
  { query: { enabled: () => !!vehicleId.value && !!vehicleLoadout.value } },
);

const { data: stockSlots } = useModelLoadoutSlots(() => props.model.slug, {
  query: { enabled: () => !!hullUrl.value },
});

// The picked vehicle's loadout once it is loaded; until then, and for a vehicle
// with no loadout of ours, the stock one stays drawn.
const slots = computed<LoadoutSlot[]>(() =>
  vehicleId.value && vehicleLoadout.value && vehicleSlots.value
    ? vehicleSlots.value
    : (stockSlots.value ?? []),
);

const previewSlots = (list: LoadoutSlot[], prefix = ""): PreviewSlot[] =>
  list.map((slot) => {
    const path = `${prefix}${slot.name}`;

    return {
      name: slot.name,
      path,
      part: slot.emptied ? null : (slot.fitted ?? slot.stock ?? null),
      docked: !!slot.docked,
      active: false,
      refitted: !!slot.fitted && slot.fitted.id !== slot.stock?.id,
      category: filedCategory(slot),
      slots: previewSlots(slot.slots, `${path}/`),
    };
  });

const captureModel = computed<HoloModel | undefined>(() => {
  if (!hullUrl.value || !preview.value || !slots.value.length) return;

  return {
    path: hullUrl.value,
    size: preview.value.holoHull?.size ?? undefined,
    mounts: loadoutMounts(preview.value, previewSlots(slots.value)),
  };
});

// What the views were last drawn from, so the markers always match the
// pictures: a newer loadout only takes over once its own capture is in.
const captured = ref<{ views: BlueprintCaptures; slots: LoadoutSlot[] }>();
const capturing = ref(false);
const capturer = ref<InstanceType<typeof HoloViewer>>();

let captureRequest = 0;

const capture = async () => {
  const request = ++captureRequest;
  const drawnSlots = slots.value;
  await nextTick();

  const result = await capturer.value?.captureBlueprint(
    slotPositions(preview.value?.ports ?? [], drawnSlots),
  );
  if (request !== captureRequest) return;

  if (result) captured.value = { views: result, slots: drawnSlots };
  capturing.value = false;
};

const captureKey = computed(() =>
  captureModel.value
    ? `${captureModel.value.path}|${slots.value === stockSlots.value ? "stock" : vehicleLoadout.value?.id}`
    : "",
);

// A new key mounts a new viewer for it (keyed below), and any capture still
// running for the old one is dropped.
watch(
  captureKey,
  (key) => {
    captureRequest += 1;
    capturing.value = !!key;
  },
  { immediate: true },
);

watch(capturer, (viewer) => {
  if (viewer && capturing.value) void capture();
});

watch(
  () => props.model.slug,
  () => {
    captured.value = undefined;
  },
);

const captures = computed(() => captured.value?.views);

const rendered = computed(() => !!captures.value);

const marked = computed(() =>
  captured.value ? markedSlots(captured.value.slots) : [],
);

const counts = computed(() => markerCounts(marked.value));

const offeredKinds = computed(() =>
  MARKER_KINDS.filter((kind) => counts.value[kind] > 0),
);

const shownKinds = ref<Set<MarkerKind>>(new Set(["guns"]));

const toggleKind = (kind: MarkerKind) => {
  const next = new Set(shownKinds.value);
  if (next.has(kind)) {
    next.delete(kind);
  } else {
    next.add(kind);
  }
  shownKinds.value = next;
};

const shownSlots = computed(() =>
  marked.value.filter((slot) => shownKinds.value.has(slot.kind)),
);

watch(
  shownSlots,
  (shown) => {
    emit(
      "update:highlighted",
      new Set(shown.flatMap((slot) => slot.hardpointIds)),
    );
  },
  { immediate: true },
);

// What the views are drawn at: the fleetchart's own length and beam, which is
// what its pictures and the holo span.
const dimensions = computed(() => ({
  length: Number(metrics.value.fleetchartLength) || 0,
  beam: Number(metrics.value.fleetchartBeam) || 0,
  height: Number(metrics.value.height) || 0,
}));

const layout = computed(() =>
  blueprintLayout(dimensions.value, {
    variant: variant.value,
    width: viewsWidth.value,
    height: props.bandHeight,
    rear: showsRear.value || rendered.value,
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
  const url = (key: BlueprintViewKey, view: ModelViewEnum) =>
    captures.value?.[key]?.url ?? fleetchartUrl(view);

  const list: DrawnView[] = [
    {
      key: "top",
      url: url("top", ModelViewEnum.TOP),
      ...top,
      horizontal: lengthLabel.value,
      vertical: beamLabel.value,
    },
    {
      key: "side",
      url: url("side", ModelViewEnum.PORT),
      ...side,
      horizontal: lengthLabel.value,
      vertical: heightLabel.value,
    },
    {
      key: "front",
      url: url("front", ModelViewEnum.FRONT),
      ...end,
      horizontal: beamLabel.value,
      vertical: heightLabel.value,
    },
  ];

  if (showsRear.value || rendered.value) {
    list.push({
      key: "rear",
      url: url("rear", ModelViewEnum.REAR),
      ...end,
      horizontal: beamLabel.value,
      vertical: heightLabel.value,
    });
  }

  return list.filter((view) => !!view.url);
});

const viewByKey = (key: BlueprintViewKey) =>
  drawnViews.value.find((view) => view.key === key);

const isDrawn = (
  view: DrawnView | undefined,
): view is DrawnView & { url: string } => !!view?.url;

// The band puts the top view on its own and the side view over the end views;
// the stack runs them one under another, the end views side by side.
const columns = computed<BlueprintViewKey[][][]>(() =>
  variant.value === "band"
    ? [[["top"]], [["side"], ["front", "rear"]]]
    : [[["top"]], [["side"]], [["front", "rear"]]],
);

const markersOn = (key: BlueprintViewKey) =>
  shownSlots.value.flatMap((slot) => {
    const point = captures.value?.[key]?.points[slot.path];

    return point ? [{ id: slot.path, x: point[0], y: point[1] }] : [];
  });

const tenMetres = computed(() => Math.round(10 * layout.value.pxPerMetre));

const scaleLabel = computed(() =>
  [
    t("labels.shipDetail.scale", { distance: distance(10) }),
    t(
      rendered.value
        ? "labels.shipDetail.sourceHolo"
        : capturing.value
          ? "labels.shipDetail.rendering"
          : "labels.shipDetail.sourceFleetchart",
    ),
  ].join(" · "),
);

const hasViews = computed(
  () => drawnViews.value.length > 0 && layout.value.pxPerMetre > 0,
);

const bandStyle = {
  "--blueprint-column-gap": `${COLUMN_GAP}px`,
  "--blueprint-row-gap": `${ROW_GAP}px`,
  "--blueprint-end-gap": `${END_GAP}px`,
};
</script>

<template>
  <section
    v-if="drawnViews.length"
    class="blueprint"
    :class="`blueprint--${variant}`"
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
          :style="{ width: `${tenMetres}px` }"
          aria-hidden="true"
        />
        <span
          class="blueprint__caption"
          :class="{ 'blueprint__caption--busy': capturing }"
          data-test="ship-blueprint-source"
        >
          {{ scaleLabel }}
        </span>
      </div>
      <div
        v-if="rendered"
        class="blueprint__controls"
        data-test="ship-blueprint-controls"
      >
        <label v-if="ownVehicles.length" class="blueprint__select">
          <span class="blueprint__label">
            {{ t("labels.shipDetail.loadout") }}
          </span>
          <select v-model="vehicleId" data-test="ship-blueprint-loadout">
            <option value="">{{ t("labels.shipDetail.stock") }}</option>
            <option
              v-for="vehicle in ownVehicles"
              :key="vehicle.id"
              :value="vehicle.id"
            >
              {{ vehicle.name || vehicle.serial || model.name }}
            </option>
          </select>
        </label>
        <span v-if="offeredKinds.length" class="blueprint__label">
          {{ t("labels.shipDetail.show") }}
        </span>
        <button
          v-for="kind in offeredKinds"
          :key="kind"
          type="button"
          class="blueprint__chip"
          :class="{ 'blueprint__chip--on': shownKinds.has(kind) }"
          :aria-pressed="shownKinds.has(kind)"
          :data-test="`ship-blueprint-show-${kind}`"
          @click="toggleKind(kind)"
        >
          <span class="blueprint__chip-dot" aria-hidden="true" />
          {{ t(`labels.shipDetail.markers.${kind}`) }} · {{ counts[kind] }}
        </button>
      </div>
    </header>

    <div ref="views" class="blueprint__views">
      <template v-if="hasViews">
        <div
          v-for="(column, index) in columns"
          :key="index"
          class="blueprint__column"
        >
          <template v-for="group in column" :key="group.join()">
            <div class="blueprint__row">
              <BlueprintView
                v-for="view in group.map(viewByKey).filter(isDrawn)"
                :key="view.key"
                :caption="t(`labels.shipDetail.views.${view.key}`)"
                :url="view.url"
                :alt="`${model.name} ${t(`labels.shipDetail.views.${view.key}`)}`"
                :width="view.width"
                :height="view.height"
                :horizontal="view.horizontal"
                :vertical="view.vertical"
                :markers="markersOn(view.key)"
                :data-test="`ship-blueprint-view-${view.key}`"
              />
            </div>
          </template>
        </div>
      </template>
    </div>

    <div v-if="capturing && captureModel" class="blueprint__capture">
      <HoloViewer
        :key="captureKey"
        ref="capturer"
        :models="[captureModel]"
        :controllable="false"
        :auto-rotate="false"
        :backgrounds="false"
        on-demand
      />
    </div>
  </section>
</template>

<style lang="scss" scoped>
@import "index";
</style>
