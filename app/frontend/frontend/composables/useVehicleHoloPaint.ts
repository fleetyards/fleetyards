import type { Ref } from "vue";

// The paint a hangar vehicle's textured holo wears: its loadout's, else the first
// its owner picked for it that the holo has maps for, and the ship's own colours without one.
export const useVehicleHoloPaint = <T extends { id: string }>(
  paintIds: MaybeRefOrGetter<string[]>,
  holoPaints: Ref<T[]>,
  holoPaintId: Ref<string | undefined>,
) => {
  watch(
    () =>
      holoPaints.value.find((paint) => toValue(paintIds).includes(paint.id))
        ?.id,
    (paintId) => {
      holoPaintId.value = paintId;
    },
    { immediate: true },
  );
};
