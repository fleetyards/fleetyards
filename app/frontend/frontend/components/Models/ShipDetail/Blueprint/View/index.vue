<script lang="ts">
export default {
  name: "ShipDetailBlueprintView",
};
</script>

<script lang="ts" setup>
import { useCountUp } from "../useCountUp";

interface Props {
  caption: string;
  url: string;
  alt: string;
  width: number;
  height: number;
  // The dimension along the bottom edge and the one up the right edge.
  horizontal: string;
  vertical: string;
  // Drawn in by a pen, the later views after the first.
  drawing?: boolean;
  late?: boolean;
}

const props = withDefaults(defineProps<Props>(), {
  drawing: false,
  late: false,
});

const horizontalShown = useCountUp(
  () => props.horizontal,
  () => props.drawing,
);
const verticalShown = useCountUp(
  () => props.vertical,
  () => props.drawing,
);
</script>

<template>
  <figure
    class="blueprint-view"
    :class="{
      'blueprint-view--drawing': drawing,
      'blueprint-view--late': late,
    }"
    :style="{
      '--blueprint-view-width': `${width}px`,
      '--blueprint-view-height': `${height}px`,
    }"
  >
    <figcaption class="blueprint-view__caption">{{ caption }}</figcaption>
    <div class="blueprint-view__drawing">
      <div class="blueprint-view__frame">
        <img :src="url" :alt="alt" class="blueprint-view__image" />
        <template v-if="drawing">
          <span class="blueprint-view__sketch">
            <img :src="url" alt="" class="blueprint-view__sketch-image" />
          </span>
          <span class="blueprint-view__pen" aria-hidden="true" />
        </template>
      </div>
      <div class="blueprint-view__dimension blueprint-view__dimension--y">
        <span>{{ verticalShown }}</span>
      </div>
      <div class="blueprint-view__dimension blueprint-view__dimension--x">
        <span>{{ horizontalShown }}</span>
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

.blueprint-view__sketch {
  position: absolute;
  inset: 0;
  opacity: 0.5;
}

.blueprint-view__sketch-image {
  display: block;
  width: 100%;
  height: 100%;
  max-width: none;
  object-fit: fill;
  filter: brightness(0) invert(0.62) sepia(1) hue-rotate(168deg) saturate(4);
}

.blueprint-view__pen {
  position: absolute;
  top: -10px;
  bottom: -10px;
  left: 0;
  width: 1px;
  background: #d6e6f5;
  box-shadow: 0 0 12px 1px rgba(150, 190, 230, 0.8);
}

// The sketch first, the picture after it, then the dimensions.
.blueprint-view--drawing {
  --pen-duration: 1.07s;
  --pen-delay: 0.36s;

  .blueprint-view__caption {
    animation: blueprint-view-fade 0.5s ease 1.3s both;
  }

  .blueprint-view__sketch-image {
    animation: blueprint-view-wipe var(--pen-duration) ease-in-out
      var(--pen-delay) both;
  }

  // Cleared from the same side as the picture comes in.
  .blueprint-view__sketch {
    animation: blueprint-view-clear var(--pen-duration) ease-in-out
      calc(var(--pen-delay) + 0.45s) both;
  }

  .blueprint-view__image {
    animation: blueprint-view-wipe var(--pen-duration) ease-in-out
      calc(var(--pen-delay) + 0.45s) both;
  }

  .blueprint-view__pen {
    animation: blueprint-view-pen var(--pen-duration) ease-in-out
      var(--pen-delay) both;
  }

  .blueprint-view__dimension--x {
    animation: blueprint-view-grow-x 0.7s ease-out 1.56s both;
  }

  .blueprint-view__dimension--y {
    animation: blueprint-view-grow-y 0.7s ease-out 1.56s both;
  }
}

.blueprint-view--drawing.blueprint-view--late {
  --pen-duration: 0.94s;
  --pen-delay: 0.68s;
}

@keyframes blueprint-view-fade {
  from {
    opacity: 0;
  }
}

@keyframes blueprint-view-clear {
  from {
    clip-path: inset(0);
  }

  to {
    clip-path: inset(0 0 0 100%);
  }
}

@keyframes blueprint-view-wipe {
  from {
    clip-path: inset(-20px 100% -20px 0);
  }

  to {
    clip-path: inset(-20px 0);
  }
}

@keyframes blueprint-view-pen {
  0% {
    left: 0;
    opacity: 0;
  }

  1%,
  99% {
    opacity: 1;
  }

  100% {
    left: 100%;
    opacity: 0;
  }
}

@keyframes blueprint-view-grow-x {
  from {
    clip-path: inset(-20px 50%);
  }

  to {
    clip-path: inset(-20px);
  }
}

@keyframes blueprint-view-grow-y {
  from {
    clip-path: inset(50% -40px);
  }

  to {
    clip-path: inset(-40px);
  }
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
