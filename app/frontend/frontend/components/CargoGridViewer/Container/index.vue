<script lang="ts">
export default {
  name: "CargoGridViewerContainer",
};
</script>

<script lang="ts" setup>
import type { EdgesGeometry, LineBasicMaterial } from "three";
import { buildContainerModel, type ContainerModel } from "../containerModels";
import { buildSkinnedContainer } from "../containerSkins";

interface Props {
  // Tells it from every other container on the canvas.
  containerKey: string;
  size: number;
  position: [number, number, number];
  dimensions: [number, number, number];
  color: string;
  edges: EdgesGeometry;
  edgeMaterial: LineBasicMaterial;
  model?: ContainerModel;
}

const props = withDefaults(defineProps<Props>(), { model: undefined });

const modelled = computed(() =>
  props.model ? buildContainerModel(props.model, props.dimensions) : undefined,
);

const skinned = computed(() =>
  props.model
    ? undefined
    : buildSkinnedContainer(props.size, props.dimensions, props.containerKey),
);

const dispose = (mesh: typeof skinned.value) => mesh?.geometry.dispose();

watch(skinned, (_mesh, previous) => dispose(previous));

onBeforeUnmount(() => dispose(skinned.value));
</script>

<template>
  <TresGroup :position="position">
    <TresGroup :user-data="{ containerKey }">
      <primitive v-if="modelled" :object="modelled" :dispose="null" />
      <primitive v-else-if="skinned" :object="skinned" />
      <template v-else>
        <TresMesh>
          <TresBoxGeometry :args="dimensions" />
          <TresMeshStandardMaterial
            :color="color"
            :transparent="true"
            :opacity="0.6"
          />
        </TresMesh>
        <TresLineSegments :geometry="edges" :material="edgeMaterial" />
      </template>
    </TresGroup>
  </TresGroup>
</template>
