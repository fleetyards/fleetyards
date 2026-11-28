<script lang="ts">
export default {
  name: "PresenceDot",
};
</script>

<script lang="ts" setup>
import { useI18n } from "@/shared/composables/useI18n";

interface Props {
  online: boolean;
  /** `on-avatar` overhangs the frame it sits in; `inline` sits in a text row. */
  variant?: "inline" | "on-avatar";
  /** The reader's own dot while they hide their status from everybody else. */
  hiddenFromOthers?: boolean;
}

const props = withDefaults(defineProps<Props>(), {
  variant: "inline",
  hiddenFromOthers: false,
});

const { t } = useI18n();

const label = computed(() => {
  if (!props.online) return t("labels.user.offline");

  return props.hiddenFromOthers
    ? t("labels.user.onlineHidden")
    : t("labels.user.online");
});
</script>

<template>
  <span
    v-tooltip="label"
    class="presence-dot"
    :class="[
      `presence-dot-${variant}`,
      {
        'presence-dot-online': online,
        'presence-dot-offline': !online,
        'presence-dot-hidden': online && hiddenFromOthers,
      },
    ]"
    role="img"
    :aria-label="label"
  />
</template>

<style lang="scss" scoped>
@import "index";
</style>
