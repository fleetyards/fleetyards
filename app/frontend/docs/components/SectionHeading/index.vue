<script lang="ts">
export default {
  name: "DocsSectionHeading",
};
</script>

<script lang="ts" setup>
import Heading from "@/shared/components/base/Heading/index.vue";
import BaseText from "@/shared/components/base/Text/index.vue";
import {
  HeadingLevelEnum,
  HeadingSizeEnum,
} from "@/shared/components/base/Heading/types";

type Props = {
  title: string;
  id?: string;
  lead?: string;
};

withDefaults(defineProps<Props>(), {
  id: undefined,
  lead: undefined,
});
</script>

<template>
  <div :id="id" class="docs-section-heading">
    <Heading :level="HeadingLevelEnum.H2" :size="HeadingSizeEnum.XXL">
      {{ title }}
    </Heading>
    <BaseText v-if="lead || $slots.default" muted no-spacing>
      <slot>{{ lead }}</slot>
    </BaseText>
  </div>
</template>

<style lang="scss" scoped>
.docs-section-heading {
  display: flex;
  flex-direction: column;
  gap: 0.375rem;
  margin: 2.5rem 0 1rem;
  scroll-margin-top: 5rem;
  max-width: 760px;
}
</style>
