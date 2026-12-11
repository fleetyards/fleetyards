<script lang="ts">
export default {
  name: "RaffleWinnerReel",
};
</script>

<script lang="ts" setup>
import { useIntersectionObserver, useRafFn } from "@vueuse/core";
import { reelAt, SPIN_MS, STOP } from "./reel";

type Props = {
  // What the reel runs through; empty while the entrants load.
  names: string[];
};

const props = defineProps<Props>();

const emit = defineEmits<{
  done: [];
}>();

const ROW_HEIGHT = 40;
const ROWS_EITHER_SIDE = 3;

const reel = useTemplateRef<HTMLElement>("reel");
const ms = ref(0);
const inView = ref(false);

const locked = computed(() => ms.value >= SPIN_MS);
const position = computed(() => reelAt(ms.value));

const rows = computed(() => {
  const middle = Math.round(position.value);

  return Array.from(
    { length: ROWS_EITHER_SIDE * 2 + 1 },
    (_, index) => middle - ROWS_EITHER_SIDE + index,
  )
    .filter((index) => index in props.names)
    .map((index) => {
      const offset = index - position.value;
      const distance = Math.abs(offset);

      return {
        index,
        name: props.names[index],
        winner: locked.value && index === STOP,
        style: {
          transform: `translateY(${offset * ROW_HEIGHT}px) scale(${Math.max(0.7, 1.1 - distance * 0.13)})`,
          opacity: Math.max(0, 1 - distance * 0.34),
        },
      };
    });
});

const { pause, resume } = useRafFn(
  ({ delta }) => {
    ms.value = Math.min(SPIN_MS, ms.value + delta);
    if (!locked.value) return;

    pause();
    emit("done");
  },
  { immediate: false },
);

// Nobody misses the draw below the fold: it starts once most of it is seen.
const { stop } = useIntersectionObserver(
  reel,
  (entries) => {
    if (entries.some((entry) => entry.isIntersecting)) inView.value = true;
  },
  { threshold: 0.6 },
);

watch(
  () => inView.value && props.names.length > 0,
  (ready) => {
    if (!ready) return;
    stop();
    resume();
  },
);
</script>

<template>
  <div
    ref="reel"
    class="raffle-reel"
    :class="{ 'raffle-reel--locked': locked }"
    aria-hidden="true"
    data-test="raffle-reel"
  >
    <div
      v-for="row in rows"
      :key="row.index"
      class="raffle-reel__row"
      :style="row.style"
    >
      <span
        class="raffle-reel__name"
        :class="{ 'raffle-reel__name--winner': row.winner }"
      >
        {{ row.name }}
      </span>
    </div>
    <div class="raffle-reel__frame" />
  </div>
</template>

<style lang="scss" scoped>
.raffle-reel {
  --raffle-gold: var(--color-gold, #d4af37);

  position: relative;
  height: 200px;
  margin-bottom: 12px;
  overflow: hidden;
}

.raffle-reel__row {
  position: absolute;
  inset: 80px 16px auto;
  display: flex;
  align-items: center;
  justify-content: center;
  height: 40px;
  color: var(--color-lifted);
  font-family: Orbitron, sans-serif;
  font-size: 1rem;
  will-change: transform;
}

.raffle-reel__name {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  transition: opacity 0.4s;
}

.raffle-reel--locked .raffle-reel__name {
  opacity: 0.3;
}

.raffle-reel--locked .raffle-reel__name--winner {
  color: var(--raffle-gold);
  opacity: 1;
  animation: raffle-reel-win 0.5s ease-out;
}

.raffle-reel__frame {
  position: absolute;
  inset: 76px 2px auto;
  height: 48px;
  border: 2px solid var(--color-edge);
  border-radius: var(--radius-control);
  pointer-events: none;
  transition:
    border-color 0.4s,
    box-shadow 0.4s;
}

.raffle-reel--locked .raffle-reel__frame {
  border-color: var(--raffle-gold);
  box-shadow: inset 0 0 20px
    color-mix(in srgb, var(--raffle-gold) 35%, transparent);
}

@keyframes raffle-reel-win {
  50% {
    transform: scale(1.2);
  }
}
</style>
