<script lang="ts">
export default {
  name: "FleetTaskForceOrbitMap",
};
</script>

<script lang="ts" setup>
import { LocationKindEnum, useLocationTree } from "@/services/fyApi";
import {
  orbitLayout,
  type OrbitMarker,
} from "@/frontend/components/Fleets/TaskForces/OrbitMap/layout";

const ORBITING: LocationKindEnum[] = [
  LocationKindEnum.PLANET,
  LocationKindEnum.MOON,
];

type Props = {
  systemSlug: string;
  // Where the system's Task Forces are stationed: a planet or moon by id, or
  // `null` for one stationed at the star itself.
  markers: OrbitMarker[];
};

const props = defineProps<Props>();

const { data: tree } = useLocationTree(
  computed(() => props.systemSlug),
  { query: { staleTime: Infinity } },
);

// What orbits the star: the star's own children in the tree, in orbit order.
const bodies = computed(() =>
  (tree.value?.children ?? [])
    .filter((node) => node.location.kind === LocationKindEnum.STAR)
    .flatMap((star) => star.children)
    .filter((node) => ORBITING.includes(node.location.kind))
    .map((node) => ({
      id: node.location.id,
      name: node.location.name ?? "",
      position: node.location.position,
    })),
);

const layout = computed(() => orbitLayout(bodies.value, props.markers));
</script>

<template>
  <svg
    class="orbit-map"
    :viewBox="`0 0 ${layout.width} ${layout.height}`"
    :width="layout.width"
    :height="layout.height"
    aria-hidden="true"
  >
    <ellipse
      v-for="body in layout.bodies"
      :key="`orbit-${body.id}`"
      :cx="layout.centerX"
      :cy="layout.centerY"
      :rx="body.orbitX"
      :ry="body.orbitY"
      class="orbit-map__orbit"
      :class="{ 'orbit-map__orbit--marked': body.marked }"
    />
    <circle
      :cx="layout.centerX"
      :cy="layout.centerY"
      r="6"
      class="orbit-map__star"
    />
    <circle
      v-if="layout.starMarked"
      :cx="layout.centerX"
      :cy="layout.centerY"
      r="12"
      class="orbit-map__ring"
    />
    <g v-for="body in layout.bodies" :key="`body-${body.id}`">
      <circle
        :cx="body.x"
        :cy="body.y"
        :r="body.marked ? 4.5 : 3"
        class="orbit-map__body"
        :class="{ 'orbit-map__body--marked': body.marked }"
      />
      <template v-if="body.marked">
        <circle :cx="body.x" :cy="body.y" r="10" class="orbit-map__ring" />
        <text
          :x="body.labelX"
          :y="body.y + 3"
          :text-anchor="body.labelAnchor"
          class="orbit-map__label"
        >
          {{ body.name }}
        </text>
      </template>
    </g>
  </svg>
</template>

<style lang="scss" scoped>
.orbit-map {
  flex-shrink: 0;
  max-width: 100%;
  height: auto;
  overflow: visible;
}

.orbit-map__orbit {
  fill: none;
  stroke: rgb(122 130 136 / 0.3);
}

.orbit-map__orbit--marked {
  stroke: color-mix(in srgb, var(--color-primary) 45%, transparent);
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

.orbit-map__label {
  fill: color-mix(in srgb, var(--color-primary) 55%, white);
  font-family: "Orbitron", tahoma, sans-serif;
  font-size: 9px;
  letter-spacing: 0.12em;
  text-transform: uppercase;
}
</style>
