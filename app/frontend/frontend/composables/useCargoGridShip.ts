import {
  useModel as useModelQuery,
  useModelModules as useModelModulesQuery,
  type Model,
  type ModelModule,
} from "@/services/fyApi";
import { computeGreedyFill } from "@/frontend/components/CargoGridViewer/constants";
import type { CargoHold } from "@/services/fyApi";

export function useCargoGridShip(slug: Ref<string | undefined>) {
  const {
    data: modelData,
    isLoading: loading,
    isPlaceholderData,
  } = useModelQuery(
    computed(() => slug.value || ""),
    {
      query: {
        enabled: computed(() => !!slug.value),
      },
    },
  );

  const { data: modulesData, isLoading: modulesLoading } = useModelModulesQuery(
    computed(() => slug.value || ""),
    undefined,
    {
      query: {
        enabled: computed(() => !!slug.value),
      },
    },
  );

  // Until another ship's answer is in, the query still holds the last one's.
  const model = computed<Model | undefined>(() =>
    slug.value && !isPlaceholderData.value ? modelData.value : undefined,
  );

  watch(slug, (newSlug, oldSlug) => {
    if (newSlug !== oldSlug) {
      selectedModuleSlugs.value = new Set();
    }
  });

  const availableModules = computed<ModelModule[]>(() => {
    if (!slug.value) return [];
    return modulesData.value?.items || [];
  });

  const modulesWithCargo = computed(() =>
    availableModules.value.filter((m) => m.cargoHolds?.length),
  );

  const selectedModuleSlugs = ref<Set<string>>(new Set());

  const toggleModule = (moduleSlug: string) => {
    const next = new Set(selectedModuleSlugs.value);
    if (next.has(moduleSlug)) {
      next.delete(moduleSlug);
    } else {
      next.add(moduleSlug);
    }
    selectedModuleSlugs.value = next;
  };

  const setModuleSlugs = (slugs: string[]) => {
    selectedModuleSlugs.value = new Set(slugs);
  };

  const combinedCargoHolds = computed<CargoHold[]>(() => {
    const base = model.value?.cargoHolds || [];
    const moduleCargo = availableModules.value
      .filter((m) => selectedModuleSlugs.value.has(m.slug))
      .flatMap((m) => m.cargoHolds || []);
    return [...base, ...moduleCargo];
  });

  const angledImage = computed(() => {
    if (!model.value) return undefined;
    return model.value.media.angledViewColored || model.value.media.angledView;
  });

  const shipRoute = computed(() => {
    if (!model.value) return undefined;
    return { name: "ship", params: { slug: model.value.slug } };
  });

  const getGreedyFillCounts = () => {
    if (!combinedCargoHolds.value.length) return {};
    return computeGreedyFill(combinedCargoHolds.value);
  };

  // Loaded with what it can be fitted with, so its holds are all there.
  const ready = computed(
    () => !!model.value && !loading.value && !modulesLoading.value,
  );

  return {
    model,
    loading,
    ready,
    availableModules,
    modulesWithCargo,
    selectedModuleSlugs: computed(() => selectedModuleSlugs.value),
    combinedCargoHolds,
    angledImage,
    shipRoute,
    toggleModule,
    setModuleSlugs,
    getGreedyFillCounts,
  };
}
