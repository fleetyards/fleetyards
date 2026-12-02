<script lang="ts">
export default {
  name: "FleetTaskForceEmblem",
};
</script>

<script lang="ts" setup>
type Props = {
  mark: string;
  size?: number;
};

const props = withDefaults(defineProps<Props>(), { size: 48 });

const style = computed(() => ({
  width: `${props.size}px`,
  height: `${props.size}px`,
  fontSize: `${Math.round(props.size * 0.27)}px`,
}));
</script>

<template>
  <span class="task-force-emblem" :style="style" aria-hidden="true">
    {{ mark }}
  </span>
</template>

<style lang="scss" scoped>
.task-force-emblem {
  display: inline-flex;
  flex-shrink: 0;
  align-items: center;
  justify-content: center;
  border: 1px solid var(--color-edge);
  border-radius: 8px;
  background: var(--color-gray-black);
  color: color-mix(in srgb, var(--color-primary) 55%, white);
  font-family: "Orbitron", tahoma, sans-serif;
  letter-spacing: 0.08em;
}
</style>
