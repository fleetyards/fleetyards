<script lang="ts">
export default {
  name: "CargoGridViewerModelLighting",
};
</script>

<script lang="ts" setup>
import { useTres } from "@tresjs/core";
import {
  type MeshStandardMaterial,
  PMREMGenerator,
  type WebGLRenderer,
} from "three";
import { RoomEnvironment } from "three/examples/jsm/environments/RoomEnvironment.js";
import { type ContainerModel } from "../containerModels";

interface Props {
  models: ContainerModel[];
}

const props = defineProps<Props>();

// Lit by a room of their own, as their metal would be black without one, and
// as the plain boxes would be bleached by it.
const { renderer } = useTres();

const room = new RoomEnvironment();
const generator = new PMREMGenerator(renderer as WebGLRenderer);
const environment = generator.fromScene(room, 0.04).texture;
generator.dispose();
room.dispose();

const materials = () =>
  props.models.flatMap(({ parts }) =>
    parts.map(({ material }) => material as MeshStandardMaterial),
  );

watch(
  () => props.models,
  () => {
    for (const material of materials()) {
      material.envMap = environment;
      material.needsUpdate = true;
    }
  },
  { immediate: true },
);

onBeforeUnmount(() => {
  for (const material of materials()) {
    if (material.envMap === environment) material.envMap = null;
  }
  environment.dispose();
});
</script>

<template>
  <slot />
</template>
