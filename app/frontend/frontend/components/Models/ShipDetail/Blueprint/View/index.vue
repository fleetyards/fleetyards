<script lang="ts">
export default {
  name: "ShipDetailBlueprintView",
};
</script>

<script lang="ts" setup>
export interface BlueprintMarker {
  id: string;
  x: number;
  y: number;
}

type Props = {
  caption: string;
  url: string;
  alt: string;
  width: number;
  height: number;
  // The dimension along the bottom edge and the one up the right edge.
  horizontal: string;
  vertical: string;
  markers?: BlueprintMarker[];
};

withDefaults(defineProps<Props>(), {
  markers: () => [],
});
</script>

<template>
  <figure
    class="blueprint-view"
    :style="{
      '--blueprint-view-width': `${width}px`,
      '--blueprint-view-height': `${height}px`,
    }"
  >
    <figcaption class="blueprint-view__caption">{{ caption }}</figcaption>
    <div class="blueprint-view__drawing">
      <div class="blueprint-view__frame">
        <img :src="url" :alt="alt" class="blueprint-view__image" />
        <span
          v-for="marker in markers"
          :key="marker.id"
          class="blueprint-view__marker"
          :style="{ left: `${marker.x * 100}%`, top: `${marker.y * 100}%` }"
          data-test="ship-blueprint-marker"
        />
      </div>
      <div class="blueprint-view__dimension blueprint-view__dimension--y">
        <span>{{ vertical }}</span>
      </div>
      <div class="blueprint-view__dimension blueprint-view__dimension--x">
        <span>{{ horizontal }}</span>
      </div>
    </div>
  </figure>
</template>

<style lang="scss" scoped>
.blueprint-view {
  margin: 0;
}

.blueprint-view__caption {
  height: 22px;
  font-family: "Orbitron", tahoma, sans-serif;
  font-size: 0.625rem;
  letter-spacing: 0.2em;
  text-transform: uppercase;
  color: rgba(150, 190, 230, 0.75);
}

.blueprint-view__drawing {
  display: grid;
  grid-template-columns: var(--blueprint-view-width) 12px;
  gap: 12px;
  align-items: center;
}

.blueprint-view__frame {
  position: relative;
  width: var(--blueprint-view-width);
  height: var(--blueprint-view-height);
}

// The views read as one drawing whatever they were made from: the fleetchart
// pictures and the holo's renders are both tinted to the blueprint's blue.
.blueprint-view__image {
  display: block;
  width: 100%;
  height: 100%;
  max-width: none;
  object-fit: fill;
  filter: grayscale(1) sepia(1) hue-rotate(170deg) saturate(2.2)
    brightness(1.05);
  opacity: 0.9;
}

.blueprint-view__marker {
  position: absolute;
  width: 14px;
  height: 14px;
  margin: -7px 0 0 -7px;
  border: 2px solid $primary;
  border-radius: 50%;
  background: rgba($primary, 0.35);
  box-shadow: 0 0 0 5px rgba($primary, 0.18);
  pointer-events: none;
}

.blueprint-view__dimension {
  position: relative;
  box-sizing: border-box;
  border-color: rgba(150, 190, 230, 0.55);
  border-style: solid;

  &::before {
    content: "";
    position: absolute;
    background: rgba(150, 190, 230, 0.55);
  }

  span {
    position: absolute;
    top: 50%;
    left: 50%;
    padding: 0 8px;
    background: #0c1520;
    color: #d6e6f5;
    font-family: "Orbitron", tahoma, sans-serif;
    font-size: 0.625rem;
    letter-spacing: 0.12em;
    text-transform: uppercase;
    white-space: nowrap;
  }

  &--x {
    height: 12px;
    border-width: 0 1px;

    &::before {
      top: 50%;
      right: 0;
      left: 0;
      height: 1px;
    }

    span {
      transform: translate(-50%, -50%);
    }
  }

  &--y {
    width: 12px;
    height: var(--blueprint-view-height);
    border-width: 1px 0;

    &::before {
      top: 0;
      bottom: 0;
      left: 50%;
      width: 1px;
    }

    span {
      transform: translate(-50%, -50%) rotate(-90deg);
    }
  }
}
</style>
