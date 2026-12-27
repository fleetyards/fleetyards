import { type MediaFile, useModel } from "@/services/fyApi";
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
  // The ship's textured hull without its parts, shown in the holo's place.
  hull?: MaybeRefOrGetter<MediaFile | undefined>;
};

// The ship's textured holo in a paint. Nothing where the holo has no maps for
// the paint asked for, rather than the ship in colours that are not its.
export const usePaintedHolo = (
  modelSlug: MaybeRefOrGetter<string>,
  { wanted, paintId, ownPaintIds, hull }: Options,
) => {
  const { data: model } = useModel(() => toValue(modelSlug), {
    query: { enabled: () => toValue(wanted) },
  });

  // The hull shares the lite export's atlas, so only that one's maps fit it.
  const { holoModel, holoPaints, holoPaintId, texturedHoloLite } = useModelHolo(
    model,
    ModelStateEnum.FLIGHT,
    { textured: true, lite: true },
  );

  const picked = computed(() => toValue(paintId) || undefined);

  useVehicleHoloPaint(
    () => (picked.value ? [picked.value] : (toValue(ownPaintIds) ?? [])),
    holoPaints,
    holoPaintId,
  );

  const hullFile = computed(() =>
    texturedHoloLite.value ? toValue(hull) : undefined,
  );

  const paintedHolo = computed(() => {
    if (!toValue(wanted) || !holoModel.value?.textured) return undefined;

    const paintable =
      !picked.value ||
      holoPaints.value.some((paint) => paint.id === picked.value);

    if (!paintable) return undefined;

    return hullFile.value
      ? {
          ...holoModel.value,
          path: hullFile.value.url,
          size: hullFile.value.size ?? undefined,
        }
      : holoModel.value;
  });

  // Whether it leaves its ports for the caller to put parts on.
  const paintedHull = computed(() => !!paintedHolo.value && !!hullFile.value);

  return { paintedHolo, paintedHull };
};
