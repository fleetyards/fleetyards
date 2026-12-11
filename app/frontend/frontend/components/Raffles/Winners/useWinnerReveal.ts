import {
  useLocalStorage,
  usePreferredReducedMotion,
  useTimeoutFn,
} from "@vueuse/core";
import type { MaybeRefOrGetter } from "vue";
import { useRaffleEntrants, type Raffle } from "@/services/fyApi";
import { buildReel } from "./Reel/reel";

// Every entrant is public, but a reel only passes so many of them.
const ENTRANTS = "100";

// Enough to remember every raffle in recent memory without growing for good.
const REMEMBERED = 50;

// How long the winner is held back for the entrants to load.
const PATIENCE_MS = 4000;

/**
 * The drawing of a raffle's winner, played to each visitor once and again
 * whenever they ask. A winner promoted after a forfeit is drawn anew.
 */
export const useWinnerReveal = (raffle: MaybeRefOrGetter<Raffle>) => {
  const reducedMotion = usePreferredReducedMotion();
  const seen = useLocalStorage<string[]>("fy-raffle-reveals", []);

  const winner = computed(() => toValue(raffle).currentWinner?.username);
  const key = computed(() =>
    winner.value ? `${toValue(raffle).id}:${winner.value}` : undefined,
  );

  // The reveal on screen, which stays there once it is over.
  const shown = ref<string>();
  const run = ref(0);
  const over = ref(false);

  const available = computed(
    () =>
      !!key.value &&
      reducedMotion.value !== "reduce" &&
      toValue(raffle).entriesCount > 1,
  );

  const {
    data: entrants,
    isError,
    isPlaceholderData,
  } = useRaffleEntrants(
    () => toValue(raffle).id,
    { page: "1", perPage: ENTRANTS },
    { query: { enabled: () => available.value && !!shown.value } },
  );

  // Kept for the length of a draw, so a refetch does not reshuffle it.
  const names = shallowRef<string[]>([]);

  const giveUp = () => {
    if (!names.value.length) shown.value = undefined;
  };

  // A request that hangs or waits to be back online never fails.
  const { start: startPatience } = useTimeoutFn(giveUp, PATIENCE_MS, {
    immediate: false,
  });

  const start = () => {
    names.value = [];
    shown.value = key.value;
    over.value = false;
    run.value += 1;
    startPatience();
  };

  watch(
    [key, available],
    () => {
      if (!available.value || !key.value) {
        shown.value = undefined;
      } else if (key.value !== shown.value) {
        if (seen.value.includes(key.value)) shown.value = undefined;
        else start();
      }
    },
    { immediate: true },
  );

  watch(
    [entrants, isPlaceholderData, run],
    ([list, placeholder]) => {
      // What stands in while a raffle loads is another raffle's entrants.
      if (!list || placeholder || !winner.value || !shown.value) return;
      if (names.value.length) return;

      names.value = buildReel(
        list.items.map((entrant) => entrant.username),
        winner.value,
      );
      // Nobody to spin through after all.
      if (!names.value.length) shown.value = undefined;
    },
    { immediate: true },
  );

  watch(
    isError,
    (failed) => {
      if (failed) giveUp();
    },
    { immediate: true },
  );

  const finish = () => {
    over.value = true;

    if (key.value && !seen.value.includes(key.value)) {
      seen.value = [...seen.value, key.value].slice(-REMEMBERED);
    }
  };

  return {
    available,
    names,
    run,
    showing: computed(() => !!shown.value),
    drawing: computed(() => !!shown.value && !over.value),
    start,
    finish,
  };
};
