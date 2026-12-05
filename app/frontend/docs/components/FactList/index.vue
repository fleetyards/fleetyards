<script lang="ts">
export default {
  name: "DocsFactList",
};
</script>

<script lang="ts" setup>
export type DocsFact = {
  label: string;
  value: string;
  mono?: boolean;
};

type Props = {
  facts: DocsFact[];
  // One fact per line with the label beside the value, for values too long
  // to share a row, such as URLs.
  rows?: boolean;
};

withDefaults(defineProps<Props>(), {
  rows: false,
});
</script>

<template>
  <dl class="docs-fact-list" :class="{ 'docs-fact-list--rows': rows }">
    <div v-for="fact in facts" :key="fact.label" class="docs-fact-list__item">
      <dt class="docs-fact-list__label">{{ fact.label }}</dt>
      <dd
        class="docs-fact-list__value"
        :class="{ 'docs-fact-list__value--mono': fact.mono }"
      >
        {{ fact.value }}
      </dd>
    </div>
  </dl>
</template>

<style lang="scss" scoped>
@import "@/shared/components/rowLabel";

.docs-fact-list {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(min(100%, 180px), 1fr));
  gap: 1.25rem 2rem;
  margin: 0;
}

.docs-fact-list__item {
  min-width: 0;
}

.docs-fact-list--rows {
  grid-template-columns: 1fr;
  gap: 0;

  .docs-fact-list__item {
    display: grid;
    grid-template-columns: minmax(7rem, 9rem) 1fr;
    align-items: baseline;
    gap: 1rem;
    padding: 0.625rem 0;
    border-bottom: 1px solid var(--color-edge);

    &:first-child {
      padding-top: 0;
    }

    &:last-child {
      padding-bottom: 0;
      border-bottom: 0;
    }
  }

  .docs-fact-list__label {
    margin-bottom: 0;
  }
}

.docs-fact-list__label {
  @include row-label;
  font-size: 10px;
  margin-bottom: 0.25rem;
}

.docs-fact-list__value {
  margin: 0;
  font-size: 14px;
  line-height: 1.35;
  font-weight: 600;
  color: var(--color-lifted);
  overflow-wrap: anywhere;
}

.docs-fact-list__value--mono {
  font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
  font-size: 13px;
  font-weight: 500;
}
</style>
