<script lang="ts">
export default {
  name: "StarmapGroupBadge",
};
</script>

<script lang="ts" setup>
import { RING_SHARE } from "./icons";

interface Props {
  count: number;
  // Across, in pixels, of the marker it sits on.
  size: number;
}

const props = defineProps<Props>();

// On the ring's upper right, where its edge crosses the diagonal.
const offset = computed(
  () => `${Math.round(((props.size * RING_SHARE) / 2) * Math.SQRT1_2)}px`,
);
</script>

<template>
  <span
    class="starmap-group-badge"
    :style="{ '--starmap-group-offset': offset }"
    data-test="starmap-group-badge"
  >
    {{ count }}
  </span>
</template>

<style lang="scss" scoped>
// A count, not a selection, so it takes no colour.
.starmap-group-badge {
  display: block;
  box-sizing: border-box;
  min-width: 16px;
  height: 16px;
  padding: 0 4px;
  border: 1px solid var(--color-edge-strong);
  border-radius: 8px;
  background: var(--color-control);
  transform: translate(
    var(--starmap-group-offset),
    calc(var(--starmap-group-offset) * -1)
  );
  font-family: Orbitron, sans-serif;
  font-size: 0.5625rem;
  font-weight: 500;
  line-height: 14px;
  text-align: center;
  white-space: nowrap;
  pointer-events: none;
  color: var(--color-lifted);
}
</style>
