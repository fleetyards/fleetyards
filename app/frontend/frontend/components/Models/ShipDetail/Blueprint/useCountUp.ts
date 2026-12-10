import { useRafFn } from "@vueuse/core";

const DELAY_MS = 1560;
const COUNT_MS = 900;

// The number in a label at a share of its value, in the form it is written:
// a mark with three digits after it parts thousands, not decimals.
export const countedLabel = (label: string, share: number) =>
  label.replace(/\d+(?:[.,]\d+)*/, (number) => {
    const [, whole, mark = "", decimals = ""] =
      /^(.*?)(?:([.,])(\d{1,2}))?$/.exec(number) ?? [];
    const value = Number(`${whole.replace(/[.,]/g, "")}.${decimals}`) * share;

    return value.toFixed(decimals.length).replace(".", mark);
  });

// A label whose number counts up while its line is drawn.
export const useCountUp = (label: () => string, running: () => boolean) => {
  const share = ref(1);
  let elapsed = 0;

  const { pause, resume } = useRafFn(
    ({ delta }) => {
      elapsed += delta;
      const at = Math.min(Math.max((elapsed - DELAY_MS) / COUNT_MS, 0), 1);
      share.value = 1 - (1 - at) ** 3;
      if (at === 1) pause();
    },
    { immediate: false },
  );

  watch(
    running,
    (run) => {
      pause();
      share.value = run ? 0 : 1;
      if (!run) return;

      elapsed = 0;
      resume();
    },
    { immediate: true },
  );

  return computed(() =>
    share.value < 1 ? countedLabel(label(), share.value) : label(),
  );
};
