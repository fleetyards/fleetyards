<script lang="ts">
export default {
  name: "StarmapMarkerPin",
};
</script>

<script lang="ts" setup>
import { markerIcon, type StarmapMarker } from "./hangar";

interface Props {
  marker: StarmapMarker;
}

defineProps<Props>();

// The reader's own were clicked, to choose who sees one.
const emit = defineEmits<{ share: [] }>();
</script>

<template>
  <component
    :is="marker.user ? 'span' : 'button'"
    :type="marker.user ? undefined : 'button'"
    class="starmap-marker-pin"
    :class="{ 'starmap-marker-pin--theirs': marker.user }"
    data-test="starmap-marker-pin"
    @click="!marker.user && emit('share')"
  >
    <i class="fa-duotone" :class="markerIcon(marker.kind)" aria-hidden="true" />
    <span class="starmap-marker-pin__name">{{ marker.name }}</span>
  </component>
</template>

<style lang="scss" scoped>
.starmap-marker-pin {
  display: flex;
  justify-content: center;
  align-items: center;
  box-sizing: border-box;
  width: 20px;
  height: 20px;
  padding: 0;
  border: 1px solid var(--color-gold);
  border-radius: 50%;
  background: var(--color-control);
  color: var(--color-gold);
  font-size: 0.5625rem;
  cursor: pointer;
  // Html sets none on its wrapper: it is hovered for its tooltip.
  pointer-events: auto;

  // Easier to hit than it is big.
  &::after {
    content: "";
    position: absolute;
    inset: -8px;
  }

  &--theirs {
    cursor: default;
    border-color: var(--color-primary);
    color: var(--color-primary);
  }

  // Beside the pin, so the pin itself stays on the spot.
  &__name {
    position: absolute;
    left: calc(100% + 5px);
    max-width: 160px;
    overflow: hidden;
    text-overflow: ellipsis;
    white-space: nowrap;
    font-family: Orbitron, sans-serif;
    color: var(--color-lifted);
  }
}
</style>
