<script lang="ts">
export default {
  name: "LoadoutPreview",
};
</script>

<script lang="ts" setup>
import {
  FeatureFlagName,
  type ModelLoadoutPreviewServicingArea,
  ModelLoadoutStateEnum,
  useModelLoadoutPreview,
} from "@/services/fyApi";
import {
  loadoutCargoGrids,
  loadoutHull,
  loadoutMounts,
  type PreviewSlot,
} from "@/frontend/utils/loadoutPreview";
import { usePaintedHolo } from "@/frontend/composables/usePaintedHolo";
import { useHoloDoors } from "@/frontend/composables/useHoloDoors";
import { useLoadoutHoloCard } from "@/frontend/composables/useLoadoutHoloCard";
import LoadoutHoloCard from "@/frontend/components/Loadout/HoloCard/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { useFeatures } from "@/frontend/composables/useFeatures";
import { useMobile } from "@/shared/composables/useMobile";
import type { HoloFrameInsets } from "@/shared/components/HoloViewer/frameInsets";

type Props = {
  modelSlug: string;
  // The fitting's slot tree; without one the stock ship is shown.
  slots?: PreviewSlot[];
  // `inline` turns slowly on its own, as the ship page's small holo does;
  // `stage` is the inline holo filling the box it is put in, with the holo's
  // controls, and opens full screen; `backdrop` fills the box too, still and
  // closer, as a see-through hologram in the angled render's pose.
  variant?: "inline" | "stage" | "backdrop";
  // A backdrop turned by the viewer, with the holo's controls.
  interactive?: boolean;
  // A backdrop the wheel zooms rather than scrolling past.
  zoomable?: boolean;
  // A part on the holo answers the pointer with its slot's path.
  pickable?: boolean;
  // How far the controls laid over a backdrop reach into it: the ship is
  // fitted into the rest.
  insets?: HoloFrameInsets;
  // The ship painted, where there is a textured holo for it, in place of the
  // hologram: in the paint given, or in those it wears without one. With the
  // fitting's parts, where the textured hull comes without its own.
  painted?: boolean;
  paintId?: string;
  ownPaintIds?: string[];
  // Draw the areas where the ship services the ships landed in it.
  servicingAreas?: boolean;
  // The area to pick out, by key.
  highlightedArea?: string;
  // Draw the cargo grids, filled with containers.
  cargoGrids?: boolean;
  // Every door open; a click on one turns it the other way.
  doorsOpen?: boolean;
  testId?: string;
};

const props = withDefaults(defineProps<Props>(), {
  slots: undefined,
  variant: "inline",
  interactive: false,
  zoomable: false,
  pickable: false,
  insets: undefined,
  painted: false,
  paintId: undefined,
  ownPaintIds: undefined,
  servicingAreas: false,
  highlightedArea: undefined,
  cargoGrids: false,
  doorsOpen: false,
  testId: "loadout-preview",
});

const emit = defineEmits<{
  available: [available: boolean];
  // Settled that no holo is coming, so a caller can bring its picture in.
  absent: [absent: boolean];
  select: [path: string];
  point: [path: string | undefined];
  // The servicing areas placed on the holo, for a caller to list.
  servicingAreas: [areas: ModelLoadoutPreviewServicingArea[]];
  // What else the holo has to show, for a caller to offer the switches.
  overlays: [overlays: { cargoGrids: boolean; doors: boolean }];
}>();

// The pose of a ship's angled render: from ahead on its port side and well
// above, the nose towards the lower left. The export faces -Z.
const ANGLED_AZIMUTH = -135;
const ANGLED_ELEVATION = 35;

// The editor's backdrop fills the part of its frame the controls leave clear,
// with only a little room around the ship: fitted to every angle it turns
// to, it is already clear of the edges at most of them.
const BACKDROP_PADDING = 1.03;

// The inline holo's own low look, framed to the ship rather than to the
// circle it turns through, so a larger box shows a larger ship.
const INLINE_ELEVATION = 6;

const HoloViewer = defineAsyncComponent(
  () => import("@/shared/components/HoloViewer/index.vue"),
);

const viewer = ref<InstanceType<typeof HoloViewer>>();

const enableFullscreen = () => viewer.value?.enableFullscreen();

defineExpose({ enableFullscreen });

const { isFeatureEnabled } = useFeatures();

const mobile = useMobile();

const enabled = computed(() => !!props.modelSlug && !mobile.value);

const {
  data: preview,
  isError,
  isSuccess,
} = useModelLoadoutPreview(
  () => props.modelSlug,
  { state: ModelLoadoutStateEnum.FLIGHT },
  { query: { enabled } },
);

// Apart from the boxes, so pointing at an area leaves the parts as they are.
const mounts = computed(() =>
  preview.value ? loadoutMounts(preview.value, props.slots) : [],
);

const doorAnimationEnabled = computed(() =>
  isFeatureEnabled(FeatureFlagName.HOLO_DOOR_ANIMATION),
);
const doorHighlightEnabled = computed(() =>
  isFeatureEnabled(FeatureFlagName.HOLO_DOOR_HIGHLIGHT),
);

// Kept while hidden, so turning them off fades them out.
const servicingAreas = computed(() => preview.value?.servicingAreas ?? []);

const boxes = computed(() =>
  servicingAreas.value.map((area) => ({
    id: area.key,
    position: area.position as [number, number, number],
    rotation: area.rotation as [number, number, number, number],
    size: area.size as [number, number, number],
    highlighted: area.key === props.highlightedArea,
  })),
);

const cargoGrids = computed(() =>
  preview.value ? loadoutCargoGrids(preview.value, props.slots) : [],
);

// The hull as fitted: the ship's own ports, grids and doors, and those of the
// modules in its slots.
const fittedHull = computed(() =>
  preview.value ? loadoutHull(preview.value, props.slots) : undefined,
);

const doors = computed(() =>
  doorAnimationEnabled.value || doorHighlightEnabled.value
    ? (fittedHull.value?.doors ?? [])
    : [],
);

const { openDoors, toggleDoor, isOpen } = useHoloDoors(
  doors,
  () => props.doorsOpen,
);

const { t } = useI18n();

// What is under the pointer, named beside it: a part with what a click does
// to it, a door, a cargo grid or a servicing area with its figures.
const {
  pointedPath,
  pointedArea,
  pointedDoor,
  pointedCargoGrid,
  cursor,
  trackPointer,
  card,
  reset: resetCard,
} = useLoadoutHoloCard({
  preview,
  slots: () => props.slots ?? [],
  hull: fittedHull,
  doors,
  doorsAnimated: doorAnimationEnabled,
  doorsHighlighted: doorHighlightEnabled,
  isOpen,
  partHint: (slot, tapped) => {
    if (!props.pickable || !slot.changeable) return undefined;

    return tapped
      ? t("actions.holoViewer.partTap")
      : t("actions.holoViewer.part");
  },
});

const onPoint = (path: string | undefined) => {
  pointedPath.value = path;
  emit("point", path);
};

const { paintedHolo: paintedShip, paintedHull } = usePaintedHolo(
  () => props.modelSlug,
  {
    wanted: () => enabled.value && props.painted,
    paintId: () => props.paintId,
    ownPaintIds: () => props.ownPaintIds,
    hull: () => preview.value?.holoTexturedHull,
  },
);

const paintedHolo = computed(() => {
  if (!paintedShip.value || !paintedHull.value || !preview.value) {
    return paintedShip.value;
  }

  return {
    ...paintedShip.value,
    mounts: loadoutMounts(preview.value, props.slots, true),
  };
});

const hullHolo = computed(() => {
  const hull = preview.value?.holoHull;

  if (!enabled.value || !preview.value || !hull?.url) return undefined;

  return {
    path: hull.url,
    size: hull.size ?? undefined,
    mounts: mounts.value,
    boxes: boxes.value,
    cargoGrids: cargoGrids.value,
    doors: doors.value,
    openDoors: doorAnimationEnabled.value ? openDoors.value : [],
    doorTargets: doorAnimationEnabled.value || doorHighlightEnabled.value,
    doorHighlight: doorHighlightEnabled.value,
    layers: { boxes: props.servicingAreas, cargo: props.cargoGrids },
  };
});

const holoModel = computed(() => paintedHolo.value ?? hullHolo.value);

// The painted ship has no doors to open and no see-through hull for the
// overlays inside it.
const hullShown = computed(() => enabled.value && !paintedHolo.value);

watch(
  () => ({
    cargoGrids: hullShown.value && cargoGrids.value.length > 0,
    doors:
      hullShown.value && doorAnimationEnabled.value && doors.value.length > 0,
  }),
  (overlays) => emit("overlays", overlays),
  { immediate: true, deep: true },
);

watch(
  () => (hullShown.value ? servicingAreas.value : []),
  (areas) => emit("servicingAreas", areas),
  { immediate: true },
);

// Without WebGL or a hull that loads there is nothing to show.
const unavailable = ref(false);

// The hull on screen: until then a caller keeps its picture up.
const loaded = ref(false);

watch(
  () => props.modelSlug,
  () => {
    loaded.value = false;
  },
);

// Between the hull and the painted ship the viewer stays up, with its own
// loading state.
watch(
  () => holoModel.value?.path,
  () => {
    unavailable.value = false;
    resetCard();
  },
);

const shown = computed(() => !!holoModel.value && !unavailable.value);

const available = computed(() => shown.value && loaded.value);

const absent = computed(
  () =>
    !enabled.value ||
    isError.value ||
    (isSuccess.value && !holoModel.value) ||
    unavailable.value,
);

watch(available, (value) => emit("available", value), { immediate: true });

watch(absent, (value) => emit("absent", value), { immediate: true });

// Taken away by its caller, it shows nothing either, and the caller's picture
// has to come back.
onBeforeUnmount(() => {
  emit("available", false);
  emit("absent", true);
});
</script>

<template>
  <div
    v-if="shown && holoModel"
    class="loadout-preview"
    :class="`loadout-preview--${variant}`"
    :data-test="testId"
  >
    <HoloViewer
      v-if="variant === 'backdrop'"
      :models="[holoModel]"
      :auto-rotate="false"
      :azimuth="ANGLED_AZIMUTH"
      :elevation="ANGLED_ELEVATION"
      :controllable="interactive"
      :zoomable="interactive && zoomable"
      :contain-padding="BACKDROP_PADDING"
      :contain-insets="insets"
      :contain-any-angle="interactive"
      contain-align="end"
      contain
      :hologram="!paintedHolo"
      render-on-demand
      :pickable="pickable"
      @unavailable="unavailable = true"
      @loaded="loaded = true"
      @pointermove="trackPointer"
      @pointerdown="trackPointer"
      @mount-select="emit('select', $event)"
      @mount-point="onPoint"
      @box-point="pointedArea = $event"
      @door-point="pointedDoor = $event"
      @cargo-point="pointedCargoGrid = $event"
      @door-select="doorAnimationEnabled && toggleDoor($event)"
    >
      <template #actions>
        <slot name="actions" />
      </template>
      <LoadoutHoloCard
        v-if="interactive && card"
        :card="card"
        :cursor="cursor"
        :test-id="`${testId}-card`"
      />
    </HoloViewer>
    <HoloViewer
      v-else-if="variant === 'stage'"
      ref="viewer"
      :models="[holoModel]"
      :elevation="INLINE_ELEVATION"
      contain
      inline
      @unavailable="unavailable = true"
      @loaded="loaded = true"
    />
    <HoloViewer
      v-else
      :models="[holoModel]"
      :controllable="false"
      inline
      @unavailable="unavailable = true"
      @loaded="loaded = true"
    />
  </div>
</template>

<style lang="scss" scoped>
.loadout-preview {
  position: relative;
  width: 100%;

  // The inline viewer's own cap.
  &--inline {
    height: 200px;
  }

  &--stage {
    --holo-viewer-inline-max-height: none;

    height: 100%;
  }

  &--backdrop {
    height: 100%;
  }
}
</style>
