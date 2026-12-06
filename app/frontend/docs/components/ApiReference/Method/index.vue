<script lang="ts">
export default {
  name: "DocsApiMethod",
};
</script>

<script lang="ts" setup>
type Props = {
  method: string;
  // Shows a count in place of the method name, as a group's summary does.
  count?: number;
  // Shows other text in the method's colour, such as a status code.
  label?: string;
};

const props = withDefaults(defineProps<Props>(), {
  count: undefined,
  label: undefined,
});

const tone = computed(() =>
  props.method === "patch" ? "put" : props.method.toLowerCase(),
);
</script>

<template>
  <span
    class="api-method"
    :class="[`api-method--${tone}`, { 'api-method--count': count || label }]"
    :title="count ? method.toUpperCase() : undefined"
  >
    {{ count ?? label ?? method.toUpperCase() }}
  </span>
</template>

<style lang="scss" scoped>
.api-method {
  display: inline-block;
  flex: 0 0 auto;
  min-width: 4rem;
  padding: 3px 6px;
  border-radius: 6px;
  font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
  font-size: 11px;
  font-weight: 700;
  line-height: 1.2;
  letter-spacing: 0.04em;
  text-align: center;
  color: var(--color-text);
  background: var(--color-gray-black);
}

.api-method--count {
  min-width: 2.75rem;
}

.api-method--get {
  color: color-mix(in srgb, var(--color-primary) 45%, white);
  background: color-mix(in srgb, var(--color-primary) 22%, transparent);
}

.api-method--post {
  color: color-mix(in srgb, var(--color-success) 45%, white);
  background: color-mix(in srgb, var(--color-success) 20%, transparent);
}

.api-method--put {
  color: color-mix(in srgb, var(--color-warning) 50%, white);
  background: color-mix(in srgb, var(--color-warning) 20%, transparent);
}

.api-method--delete {
  color: color-mix(in srgb, var(--color-danger) 45%, white);
  background: color-mix(in srgb, var(--color-danger) 22%, transparent);
}
</style>
