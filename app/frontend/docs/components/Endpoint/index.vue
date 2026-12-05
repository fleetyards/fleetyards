<script lang="ts">
export default {
  name: "DocsEndpoint",
};
</script>

<script lang="ts" setup>
type Props = {
  method: "GET" | "POST" | "PUT" | "PATCH" | "DELETE";
  path: string;
  summary?: string;
  // The OAuth scopes a token needs for this call; any one of them is enough.
  scopes?: string[];
};

withDefaults(defineProps<Props>(), {
  summary: undefined,
  scopes: () => [],
});
</script>

<template>
  <div class="docs-endpoint">
    <span
      class="docs-endpoint__method"
      :class="`docs-endpoint__method--${method.toLowerCase()}`"
    >
      {{ method }}
    </span>
    <code class="docs-endpoint__path">{{ path }}</code>
    <span v-if="summary" class="docs-endpoint__summary">{{ summary }}</span>
    <span v-if="scopes.length" class="docs-endpoint__scopes">
      <i class="fa-light fa-key" aria-hidden="true"></i>
      <code v-for="scope in scopes" :key="scope">{{ scope }}</code>
    </span>
  </div>
</template>

<style lang="scss" scoped>
.docs-endpoint {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 0.5rem 0.875rem;
  padding: 0.625rem 0.875rem;
  background: var(--color-field);
  border: 1px solid var(--color-edge);
  border-radius: 10px;

  & + & {
    margin-top: 0.5rem;
  }
}

.docs-endpoint__method {
  flex: 0 0 auto;
  min-width: 4.25rem;
  padding: 0.125rem 0.5rem;
  border-radius: 6px;
  font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
  font-size: 12px;
  font-weight: 700;
  text-align: center;
  color: var(--color-lifted);
  background: var(--color-gray-dark);
}

.docs-endpoint__method--get {
  background: var(--color-primary);
}

.docs-endpoint__method--post {
  background: var(--color-success);
}

.docs-endpoint__method--put,
.docs-endpoint__method--patch {
  background: var(--color-warning);
}

.docs-endpoint__method--delete {
  background: var(--color-danger);
}

.docs-endpoint__path {
  font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
  font-size: 13.5px;
  font-weight: 600;
  color: var(--color-lifted);
  overflow-wrap: anywhere;
}

.docs-endpoint__summary {
  flex: 1 1 200px;
  color: var(--color-text-dim);
  font-size: 13px;
}

.docs-endpoint__scopes {
  display: inline-flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 0.375rem;
  color: var(--color-text-dim);
  font-size: 12px;

  code {
    padding: 0.0625rem 0.375rem;
    border: 1px solid var(--color-edge);
    border-radius: 999px;
    font-size: 11.5px;
  }
}
</style>
