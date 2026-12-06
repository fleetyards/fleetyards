<script lang="ts">
export default {
  name: "DocsApiFields",
};
</script>

<script lang="ts" setup>
import type { Field } from "@/docs/components/ApiReference/spec";

type Props = {
  fields: Field[];
};

defineProps<Props>();
</script>

<template>
  <dl class="api-fields">
    <div v-for="field in fields" :key="field.name" class="api-fields__row">
      <dt class="api-fields__name">
        <code>{{ field.name }}</code>
        <span v-if="field.required" class="api-fields__required">
          required
        </span>
      </dt>
      <dd class="api-fields__type">{{ field.type }}</dd>
      <dd
        v-if="field.description || field.values?.length"
        class="api-fields__description"
      >
        <span v-if="field.description">{{ field.description }}</span>
        <span v-if="field.values?.length" class="api-fields__values">
          One of
          <code v-for="value in field.values" :key="value">{{ value }}</code>
        </span>
      </dd>
    </div>
  </dl>
</template>

<style lang="scss" scoped>
.api-fields {
  display: flex;
  flex-direction: column;
  gap: 10px;
  margin: 0;
  font-size: 13.5px;
}

.api-fields__row {
  display: grid;
  grid-template-columns: minmax(0, 1fr) auto;
  gap: 4px 16px;
  padding-bottom: 10px;
  border-bottom: 1px solid var(--color-edge-faint);

  &:last-child {
    padding-bottom: 0;
    border-bottom: 0;
  }
}

.api-fields__name {
  display: flex;
  flex-wrap: wrap;
  align-items: baseline;
  gap: 2px 8px;
  min-width: 0;

  code {
    font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
    font-weight: 600;
    color: var(--color-lifted);
    overflow-wrap: anywhere;
  }
}

.api-fields__required {
  font-size: 11px;
  color: var(--color-warning);
}

.api-fields__type {
  margin: 0;
  font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
  font-size: 12.5px;
  color: var(--color-text-dim);
  overflow-wrap: anywhere;
}

.api-fields__description {
  display: flex;
  flex-direction: column;
  gap: 4px;
  grid-column: 1 / -1;
  margin: 0;
  color: var(--color-text);
  line-height: 1.5;
}

.api-fields__values {
  display: flex;
  flex-wrap: wrap;
  gap: 4px 6px;
  color: var(--color-text-dim);

  code {
    font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
    font-size: 12px;
    color: var(--color-text);
  }
}
</style>
