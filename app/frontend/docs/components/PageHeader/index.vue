<script lang="ts">
export default {
  name: "DocsPageHeader",
};
</script>

<script lang="ts" setup>
import Heading from "@/shared/components/base/Heading/index.vue";
import BaseText from "@/shared/components/base/Text/index.vue";
import { HeadingSizeEnum } from "@/shared/components/base/Heading/types";

type Props = {
  title: string;
  lead?: string;
  // The small tracked label above the title, naming the section.
  eyebrow?: string;
};

withDefaults(defineProps<Props>(), {
  lead: undefined,
  eyebrow: undefined,
});
</script>

<template>
  <header class="docs-page-header">
    <div class="docs-page-header__text">
      <div v-if="eyebrow" class="docs-page-header__eyebrow">{{ eyebrow }}</div>
      <Heading :size="HeadingSizeEnum.HERO" hero>{{ title }}</Heading>
      <BaseText v-if="lead || $slots.default" no-spacing>
        <slot>{{ lead }}</slot>
      </BaseText>
      <div v-if="$slots.meta" class="docs-page-header__meta">
        <slot name="meta" />
      </div>
    </div>
    <div v-if="$slots.actions" class="docs-page-header__actions">
      <slot name="actions" />
    </div>
  </header>
</template>

<style lang="scss" scoped>
@import "@/shared/components/rowLabel";

.docs-page-header {
  display: flex;
  flex-wrap: wrap;
  align-items: flex-end;
  justify-content: space-between;
  gap: 1.5rem;
  margin-bottom: 2rem;
}

.docs-page-header__text {
  flex: 1 1 520px;
  min-width: 0;
  max-width: 760px;
  display: flex;
  flex-direction: column;
  gap: 0.75rem;
}

.docs-page-header__eyebrow {
  @include row-label;
  color: var(--color-primary, #428bca);
}

.docs-page-header__meta,
.docs-page-header__actions {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 0.5rem;
}
</style>
