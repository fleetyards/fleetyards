<script lang="ts">
export default {
  name: "StarmapGroupBadge",
};
</script>

<script lang="ts" setup>
type Props = {
  count: number;
  // Across, in pixels, of the marker it sits on.
  size: number;
};

const props = defineProps<Props>();

const offset = computed(() => `${Math.round(props.size * 0.45)}px`);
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
// On the marker's upper right edge, in the markers' own dark and light: a
// count, not a selection, so it takes no colour.
.starmap-group-badge {
  display: block;
  min-width: 15px;
  height: 15px;
  padding: 0 4px;
  border: 1px solid rgb(238 238 238 / 55%);
  border-radius: 8px;
  background: rgb(18 20 23 / 92%);
  transform: translate(
    var(--starmap-group-offset),
    calc(var(--starmap-group-offset) * -1)
  );
  font-size: 0.625rem;
  font-weight: 600;
  line-height: 13px;
  text-align: center;
  white-space: nowrap;
  pointer-events: none;
  color: #eee;
}
</style>
