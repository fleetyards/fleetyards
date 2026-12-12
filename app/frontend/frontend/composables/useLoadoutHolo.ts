import {
  FeatureFlagName,
  ModelLoadoutStateEnum,
  useModelLoadoutPreview,
} from "@/services/fyApi";
import { useFeatures } from "@/frontend/composables/useFeatures";
import { useMobile } from "@/shared/composables/useMobile";
import { useModelsStore } from "@/frontend/stores/models";

// The 3D view's loadout holo: whether the ship has a hull holo to draw its
// loadout on, asked only once the view is open, and the switch to it. It and
// the textured holo are two looks at the ship, so one turns the other off.
export const useLoadoutHolo = (
  modelSlug: MaybeRefOrGetter<string | undefined>,
  wanted: MaybeRefOrGetter<boolean>,
  texturedHolo: Ref<boolean>,
) => {
  const mobile = useMobile();

  const { isFeatureEnabled } = useFeatures();

  // A phone draws holos only with the phone holo on: three.js crashed phones
  // on the full exports.
  const enabled = computed(
    () =>
      !!toValue(modelSlug) &&
      toValue(wanted) &&
      (!mobile.value || isFeatureEnabled(FeatureFlagName.HOLO_PHONE)),
  );

  // Asked as the flying holo asks, to share its answer.
  const { data: preview } = useModelLoadoutPreview(
    () => toValue(modelSlug) ?? "",
    { state: ModelLoadoutStateEnum.FLIGHT },
    { query: { enabled } },
  );

  const loadoutHoloAvailable = computed(
    () => enabled.value && !!preview.value?.holoHull?.url,
  );

  const modelsStore = useModelsStore();

  const loadoutHolo = computed({
    get: () => modelsStore.loadoutHolo,
    set: (shown: boolean) => {
      modelsStore.loadoutHolo = shown;
    },
  });

  const loadoutHoloShown = computed(
    () => loadoutHoloAvailable.value && loadoutHolo.value,
  );

  const toggleLoadoutHolo = () => {
    loadoutHolo.value = !loadoutHolo.value;
    if (loadoutHolo.value) texturedHolo.value = false;
  };

  watch(texturedHolo, (textured) => {
    if (textured) loadoutHolo.value = false;
  });

  return {
    loadoutHolo,
    loadoutHoloAvailable,
    loadoutHoloShown,
    toggleLoadoutHolo,
  };
};
