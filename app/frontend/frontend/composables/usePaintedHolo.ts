import { useModel } from "@/services/fyApi";
import { ModelStateEnum } from "@/frontend/composables/useModelStates";
import { useModelHolo } from "@/frontend/composables/useModelHolo";
import { useVehicleHoloPaint } from "@/frontend/composables/useVehicleHoloPaint";

type Options = {
  // Asked for: nothing is fetched before.
  wanted: MaybeRefOrGetter<boolean>;
  // The paint to show, or none for the ship as it is otherwise painted.
  paintId?: MaybeRefOrGetter<string | undefined>;
  // The paints the ship wears without one.
  ownPaintIds?: MaybeRefOrGetter<string[] | undefined>;
};

// The ship's textured holo in a paint. Nothing where the holo has no maps for
// the paint asked for, rather than the ship in colours that are not its.
export const usePaintedHolo = (
  modelSlug: MaybeRefOrGetter<string>,
  { wanted, paintId, ownPaintIds }: Options,
) => {
  const { data: model } = useModel(() => toValue(modelSlug), {
    query: { enabled: () => toValue(wanted) },
  });

  const { holoModel, holoPaints, holoPaintId } = useModelHolo(
    model,
    ModelStateEnum.FLIGHT,
    { textured: true },
  );

  const picked = computed(() => toValue(paintId) || undefined);

  useVehicleHoloPaint(
    () => (picked.value ? [picked.value] : (toValue(ownPaintIds) ?? [])),
    holoPaints,
    holoPaintId,
  );

  return computed(() => {
    if (!toValue(wanted) || !holoModel.value?.textured) return undefined;

    const paintable =
      !picked.value ||
      holoPaints.value.some((paint) => paint.id === picked.value);

    return paintable ? holoModel.value : undefined;
  });
};
