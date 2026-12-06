<script lang="ts">
export default {
  name: "DocsApiGroup",
};
</script>

<script lang="ts" setup>
import Panel from "@/shared/components/base/Panel/index.vue";
import { PanelVariantsEnum } from "@/shared/components/base/Panel/types";
import ApiMethod from "@/docs/components/ApiReference/Method/index.vue";
import ApiOperation from "@/docs/components/ApiReference/Operation/index.vue";
import type { Group } from "@/docs/components/ApiReference/spec";

type Props = {
  group: Group;
  open?: boolean;
  openOperations: Set<string>;
};

const props = withDefaults(defineProps<Props>(), {
  open: false,
});

const emit = defineEmits<{
  toggle: [];
  toggleOperation: [id: string];
}>();

const bodyId = computed(() => `api-group-${props.group.slug}-body`);

const count = computed(() => props.group.operations.length);

const access = computed(() => {
  if (props.group.public) return "public";
  if (props.group.operations.some((operation) => operation.public)) {
    return "public and signed-in";
  }
  return "needs sign-in";
});
</script>

<template>
  <Panel
    :id="`group-${group.slug}`"
    :variant="open ? PanelVariantsEnum.DEFAULT : PanelVariantsEnum.SLIM"
    :outer-spacing="false"
    class="api-group"
    data-test="api-group"
  >
    <h3 class="api-group__heading">
      <button
        type="button"
        class="api-group__toggle"
        :aria-expanded="open"
        :aria-controls="bodyId"
        @click="emit('toggle')"
      >
        <span class="api-group__name">{{ group.tag }}</span>
        <span class="api-group__meta">
          {{ count }} {{ count === 1 ? "endpoint" : "endpoints" }} ·
          {{ access }}
        </span>
        <span class="api-group__methods">
          <ApiMethod
            v-for="entry in group.methods"
            :key="entry.method"
            :method="entry.method"
            :count="entry.count"
          />
        </span>
        <i
          class="fa-light api-group__chevron"
          :class="open ? 'fa-chevron-up' : 'fa-chevron-down'"
          aria-hidden="true"
        ></i>
      </button>
    </h3>
    <div v-if="open" :id="bodyId" class="api-group__body">
      <ApiOperation
        v-for="operation in group.operations"
        :key="operation.id"
        :operation="operation"
        :open="openOperations.has(operation.id)"
        @toggle="emit('toggleOperation', operation.id)"
      />
    </div>
  </Panel>
</template>

<style lang="scss" scoped>
.api-group {
  scroll-margin-top: 1.5rem;
}

.api-group__heading {
  margin: 0;
  font: inherit;
}

.api-group__toggle {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 8px 16px;
  width: 100%;
  padding: 18px 24px;
  background: none;
  border: 0;
  color: var(--color-text);
  font: inherit;
  text-align: left;
  cursor: pointer;

  &:focus {
    outline: none;
  }

  &:focus-visible {
    outline: 2px solid var(--color-primary);
    outline-offset: -2px;
    border-radius: var(--radius-surface-inner, 14px);
  }

  @media (max-width: 575px) {
    padding: 16px 18px;
  }
}

.api-group__name {
  font-family: "Orbitron", tahoma, sans-serif;
  font-size: 18px;
  color: var(--color-lifted);
}

.api-group__meta {
  font-size: 14px;
  color: var(--color-text-dim);
}

.api-group__methods {
  display: flex;
  gap: 6px;
  margin-left: auto;
}

.api-group__chevron {
  color: var(--color-text-dim);
}

.api-group__body {
  display: flex;
  flex-direction: column;
  gap: 10px;
  padding: 0 24px 24px;

  @media (max-width: 575px) {
    padding: 0 12px 16px;
  }
}
</style>
