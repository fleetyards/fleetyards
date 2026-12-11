<script lang="ts">
export default {
  name: "ToolsIntro",
};
</script>

<template>
  <div class="tools-intro">
    <slot />
    <div class="tools-intro__actions">
      <slot name="actions" />
    </div>
  </div>
</template>

<style lang="scss" scoped>
.tools-intro {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 16px;

  &__actions {
    display: flex;
    flex-shrink: 0;
    flex-wrap: wrap;
    gap: 8px;
    justify-content: flex-end;
  }
}
</style>
