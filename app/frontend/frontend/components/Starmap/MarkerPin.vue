<script lang="ts">
export default {
  name: "StarmapMarkerPin",
};
</script>

<script lang="ts" setup>
import { isAdrift, markerIcon, type StarmapMarker } from "./hangar";

interface Props {
  marker: StarmapMarker;
}

const props = defineProps<Props>();

// Over its place, clear of the marker that stands for it.
const above = computed(() => !isAdrift(props.marker));

// The reader's own were clicked, to choose who sees one.
const emit = defineEmits<{ share: [] }>();
</script>

<template>
  <component
    :is="marker.user ? 'span' : 'button'"
    :type="marker.user ? undefined : 'button'"
    class="starmap-marker-pin"
    :class="{
      'starmap-marker-pin--theirs': marker.user,
      'starmap-marker-pin--above': above,
    }"
    :data-starmap-pin="above ? marker.id : undefined"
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

  // Only near there: dashed, and with a stalk towards the place. What it rises
  // by is pins.ts's to say.
  &--above {
    --rise: calc(6px + 26px * var(--starmap-pin-level, 1));

    border-style: dashed;
    transform: translate(
      var(--starmap-pin-x, 0px),
      calc(var(--starmap-pin-y, 0px) - var(--rise))
    );

    &::before {
      content: "";
      position: absolute;
      top: 100%;
      left: calc(50% - 0.5px);
      width: 1px;
      // The lowest's towards the place, the others' to the pin below.
      height: clamp(6px, 42px - var(--rise), 10px);
      background: currentcolor;
    }

    // Not onto the next in its stack.
    &::after {
      inset: -3px -8px;
    }
  }

  // How many more markers are in its stack.
  &[data-more]::after {
    content: attr(data-more);
    inset: auto 50% calc(100% - 4px) auto;
    padding: 0 4px;
    border-radius: 999px;
    background: var(--color-control);
    color: var(--color-lifted);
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
