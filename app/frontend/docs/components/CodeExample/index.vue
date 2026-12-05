<script lang="ts">
export default {
  name: "DocsCodeExample",
};
</script>

<script lang="ts" setup>
import hljs from "highlight.js";
import { useCopy } from "@/docs/composables/useCopy";

type Props = {
  code: string;
  language?:
    | "javascript"
    | "html"
    | "markdown"
    | "plaintext"
    | "bash"
    | "json"
    | "http";
  // Names the snippet in the bar above it, in place of the language.
  title?: string;
  flush?: boolean;
  copyOnClick?: boolean;
};

const props = withDefaults(defineProps<Props>(), {
  language: "javascript",
  title: undefined,
  flush: false,
  copyOnClick: true,
});

// highlight.js marks an element it has highlighted and skips it from then on,
// so code that changes after mounting is highlighted to a string instead.
const highlighted = computed(
  () => hljs.highlight(props.code, { language: props.language }).value,
);

const languageLabels: Record<NonNullable<Props["language"]>, string> = {
  javascript: "JavaScript",
  html: "HTML",
  markdown: "Markdown",
  plaintext: "Text",
  bash: "Shell",
  json: "JSON",
  http: "HTTP",
};

const label = computed(() => props.title || languageLabels[props.language]);

const { copy } = useCopy();

const onClick = () => {
  if (props.copyOnClick) {
    void copy(props.code);
  }
};
</script>

<template>
  <div class="code-example" :class="{ 'code-example--flush': flush }">
    <div v-if="copyOnClick" class="code-example__bar">
      <span class="code-example__label">{{ label }}</span>
      <button
        type="button"
        class="code-example__copy"
        :aria-label="`Copy ${label}`"
        @click="onClick"
      >
        <i class="fa-light fa-copy" aria-hidden="true"></i>
        <span>Copy</span>
      </button>
    </div>
    <!-- eslint-disable-next-line vue/no-v-html -->
    <pre><code :class="`hljs language-${language}`" v-html="highlighted"></code></pre>
  </div>
</template>

<style lang="scss" scoped>
@import "@/shared/components/rowLabel";

.code-example {
  margin: 1.5rem 0;
  overflow: hidden;
  background: var(--color-gray-black);
  border: 1px solid var(--color-edge);
  border-radius: 12px;

  pre {
    margin: 0;
    overflow-x: auto;
  }

  pre > code {
    display: block;
    padding: 1rem 1.25rem;
    background: transparent;
    font-size: 13px;
    line-height: 1.6;
  }
}

.code-example__bar {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 1rem;
  padding: 0.375rem 0.5rem 0.375rem 1.25rem;
  border-bottom: 1px solid var(--color-edge);
  background: rgb(255 255 255 / 3%);
}

.code-example__label {
  @include row-label;
  font-size: 10px;
}

.code-example__copy {
  display: inline-flex;
  align-items: center;
  gap: 0.375rem;
  padding: 0.25rem 0.625rem;
  border: 0;
  border-radius: 6px;
  background: transparent;
  color: var(--color-text-dim);
  font-size: 12px;
  cursor: pointer;
  transition:
    background-color 0.15s,
    color 0.15s;

  &:hover,
  &:focus-visible {
    background: rgb(255 255 255 / 8%);
    color: var(--color-lifted);
  }
}

.code-example--flush {
  margin: 0;

  pre > code {
    white-space: pre-wrap;
    overflow-wrap: anywhere;
  }
}
</style>
