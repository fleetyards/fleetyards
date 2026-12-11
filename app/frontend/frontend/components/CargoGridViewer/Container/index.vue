<script lang="ts">
export default {
  name: "CargoGridViewerContainer",
};
</script>

<script lang="ts" setup>
import type { EdgesGeometry, LineBasicMaterial } from "three";
import { containerAnchor, containerInstancesKey } from "../containerInstances";
import { modelMatrix, type ContainerModel } from "../containerModels";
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

const instances = inject(containerInstancesKey, undefined);

const anchor = computed(() =>
  props.model ? containerAnchor(props.dimensions) : undefined,
);

watchEffect((onCleanup) => {
  const placed = anchor.value;
  const { model, containerKey } = props;
  if (!placed || !model || !instances) return;

  instances.add(
    containerKey,
    placed,
    model,
    modelMatrix(model, props.dimensions),
  );
  onCleanup(() => instances.remove(containerKey, placed));
});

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
      <primitive v-if="anchor" :object="anchor" :dispose="null" />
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
