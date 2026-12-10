import { tryOnScopeDispose } from "@vueuse/core";
import { prefersReducedMotion } from "@/shared/components/HoloViewer/reveal";

export const DRAW_MS = 2600;

// Drawn once, as it scrolls well into view. Where that cannot be told, or
// motion is unwanted, it simply stands there.
export const useDrawIn = (target: Ref<HTMLElement | undefined>) => {
  const playable =
    typeof IntersectionObserver !== "undefined" && !prefersReducedMotion();

  const waiting = ref(playable);
  const drawing = ref(false);

  let observer: IntersectionObserver | undefined;
  let timer: ReturnType<typeof setTimeout> | undefined;

  const draw = () => {
    observer?.disconnect();
    waiting.value = false;
    drawing.value = true;
    timer = setTimeout(() => {
      drawing.value = false;
    }, DRAW_MS);
  };

  watch(
    target,
    (element) => {
      observer?.disconnect();
      if (!element || !waiting.value) return;

      // eslint-disable-next-line compat/compat
      observer = new IntersectionObserver(
        (entries) => {
          if (entries.some((entry) => entry.isIntersecting)) draw();
        },
        { rootMargin: "0px 0px -25% 0px" },
      );
      observer.observe(element);
    },
    { flush: "post", immediate: true },
  );

  tryOnScopeDispose(() => {
    observer?.disconnect();
    clearTimeout(timer);
  });

  return { waiting, drawing };
};
