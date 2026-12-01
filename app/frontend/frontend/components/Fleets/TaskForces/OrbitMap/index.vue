<script lang="ts">
export default {
  name: "FleetTaskForceOrbitMap",
};
</script>

<script lang="ts" setup>
type Props = {
  // What the drawing is seeded from, so a system looks the same on every visit.
  seed: string;
  // One blue marker per Task Force stationed in the system.
  markers: number;
};

const props = defineProps<Props>();

const WIDTH = 240;
const HEIGHT = 110;
const CENTER_X = WIDTH / 2;
const CENTER_Y = HEIGHT / 2;

// A small string hash, so the layout follows the name and not the visit.
const random = computed(() => {
  let state = 2166136261;
  for (const char of props.seed) {
    state = Math.imul(state ^ char.charCodeAt(0), 16777619);
  }

  return () => {
    state = Math.imul(state ^ (state >>> 15), 2246822507);
    state = Math.imul(state ^ (state >>> 13), 3266489909);
    state ^= state >>> 16;
    return (state >>> 0) / 4294967296;
  };
});

type Body = { x: number; y: number; r: number; marked: boolean };

const drawing = computed(() => {
  const next = random.value;
  const orbitCount = 3 + Math.floor(next() * 2);

  const orbits = Array.from({ length: orbitCount }, (_, index) => {
    const rx = 30 + (index * (WIDTH / 2 - 40)) / (orbitCount - 1);
    return { rx, ry: rx * 0.4, dashed: index === orbitCount - 1 };
  });

  const bodies: Body[] = orbits.map((orbit, index) => {
    const angle = next() * Math.PI * 2;
    return {
      x: CENTER_X + Math.cos(angle) * orbit.rx,
      y: CENTER_Y + Math.sin(angle) * orbit.ry,
      r: 3 + Math.round(next() * 2),
      marked: index < props.markers,
    };
  });

  return { orbits, bodies };
});
</script>

<template>
  <svg
    class="orbit-map"
    :viewBox="`0 0 ${WIDTH} ${HEIGHT}`"
    :width="WIDTH"
    :height="HEIGHT"
    aria-hidden="true"
  >
    <ellipse
      v-for="(orbit, index) in drawing.orbits"
      :key="`orbit-${index}`"
      :cx="CENTER_X"
      :cy="CENTER_Y"
      :rx="orbit.rx"
      :ry="orbit.ry"
      class="orbit-map__orbit"
      :class="{ 'orbit-map__orbit--outer': orbit.dashed }"
    />
    <circle :cx="CENTER_X" :cy="CENTER_Y" r="7" class="orbit-map__star" />
    <template v-for="(body, index) in drawing.bodies" :key="`body-${index}`">
      <circle
        :cx="body.x"
        :cy="body.y"
        :r="body.r"
        class="orbit-map__body"
        :class="{ 'orbit-map__body--marked': body.marked }"
      />
      <circle
        v-if="body.marked"
        :cx="body.x"
        :cy="body.y"
        :r="body.r + 6"
        class="orbit-map__ring"
      />
    </template>
  </svg>
</template>

<style lang="scss" scoped>
.orbit-map {
  flex-shrink: 0;
  max-width: 100%;
  height: auto;
}

.orbit-map__orbit {
  fill: none;
  stroke: rgb(122 130 136 / 0.35);
}

.orbit-map__orbit--outer {
  stroke-dasharray: 2 4;
}

.orbit-map__star {
  fill: var(--color-gold);
  opacity: 0.85;
}

.orbit-map__body {
  fill: var(--color-muted);
}

.orbit-map__body--marked {
  fill: var(--color-primary);
}

.orbit-map__ring {
  fill: none;
  stroke: var(--color-primary);
  stroke-width: 1.5;
}
</style>
