import { keepPreviousData } from "@tanstack/vue-query";
import { useComponentPorts } from "@/services/fyApi";
import {
  type PartPorts,
  type PreviewSlot,
  refittedPartKeys,
} from "@/frontend/utils/loadoutPreview";

const MAX_KEYS = 100;

// The own ports of the parts a fitting swaps in, and of those below them.
// The last answer stays while a swap asks again, so the parts on a turret do
// not drop off and come back.
export const usePartPorts = (
  slots: MaybeRefOrGetter<PreviewSlot[] | undefined>,
) => {
  const scKeys = computed(() =>
    refittedPartKeys(toValue(slots)).slice(0, MAX_KEYS),
  );

  const { data } = useComponentPorts(() => ({ scKeys: scKeys.value }), {
    query: {
      enabled: () => scKeys.value.length > 0,
      placeholderData: keepPreviousData,
    },
  });

  return computed<PartPorts>(
    () =>
      new Map(
        scKeys.value.length
          ? (data.value ?? []).map((part) => [part.scKey, part.ports])
          : [],
      ),
  );
};
