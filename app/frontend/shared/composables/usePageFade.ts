import type { Ref } from "vue";
import { useReducedMotion } from "@/shared/composables/useReducedMotion";

const DURATION = 150;

// Only the arriving page fades. Holding the old one back to fade out would
// keep it mounted on the new page's route, reading params that are not its own.
export const usePageFade = (
  page: Readonly<Ref<HTMLElement | null>>,
  key: () => string,
) => {
  const { prefersReducedMotion } = useReducedMotion();

  watch(
    key,
    () => {
      if (prefersReducedMotion.value) return;

      page.value?.animate([{ opacity: 0 }, { opacity: 1 }], {
        duration: DURATION,
        easing: "ease",
      });
    },
    { flush: "post" },
  );
};
