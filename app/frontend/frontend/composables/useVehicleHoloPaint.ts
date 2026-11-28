import type { Ref } from "vue";

// The paints a hangar vehicle's holo may wear: the ones its owner picked for
// it, of those the holo has maps for. The first is put on until the reader
// picks another or the ship's own colours.
export const useVehicleHoloPaint = <T extends { id: string }>(
  paintIds: MaybeRefOrGetter<string[]>,
  holoPaints: Ref<T[]>,
  holoPaintId: Ref<string | undefined>,
) => {
  const ownHoloPaints = computed(() =>
    holoPaints.value.filter((paint) => toValue(paintIds).includes(paint.id)),
  );

  const picked = ref(false);

  watch(
    ownHoloPaints,
    (paints) => {
      if (!picked.value && !holoPaintId.value && paints.length) {
        holoPaintId.value = paints[0].id;
      }
    },
    { immediate: true },
  );

  const pickHoloPaint = (paintId?: string) => {
    picked.value = true;
    holoPaintId.value = paintId;
  };

  return { ownHoloPaints, pickHoloPaint };
};
