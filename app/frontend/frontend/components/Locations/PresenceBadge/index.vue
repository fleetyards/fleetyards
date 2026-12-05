<script lang="ts">
export default {
  name: "LocationPresenceBadge",
};
</script>

<script lang="ts" setup>
import { useI18n } from "@/shared/composables/useI18n";
import {
  markTooltip,
  type StarmapMark,
} from "@/frontend/components/Starmap/hangar";

interface Props {
  mark?: StarmapMark;
}

const props = withDefaults(defineProps<Props>(), { mark: undefined });

const { t } = useI18n();

const tooltip = computed(() => (props.mark ? markTooltip(props.mark, t) : ""));
</script>

<template>
  <span
    v-if="mark && (mark.ships.length || mark.people.length || mark.lastSeen)"
    v-tooltip="{ content: tooltip, multiline: true, preserveLineBreaks: true }"
    class="location-presence-badge"
    data-test="location-presence-badge"
  >
    <span class="sr-only">{{ tooltip }}</span>
    <span
      v-if="mark.ships.length"
      class="location-presence-badge__part"
      aria-hidden="true"
    >
      <i class="fa-duotone fa-rocket" aria-hidden="true" />
      {{ mark.ships.length }}
    </span>
    <span
      v-if="mark.people.length"
      class="location-presence-badge__part"
      aria-hidden="true"
    >
      <i class="fa-duotone fa-user-group" aria-hidden="true" />
      {{ mark.people.length }}
    </span>
    <span
      v-if="mark.lastSeen"
      class="location-presence-badge__part"
      aria-hidden="true"
    >
      <i class="fa-duotone fa-user-astronaut" aria-hidden="true" />
    </span>
  </span>
</template>

<style lang="scss" scoped>
// The starmap's badge, so the same marks read the same on both.
.location-presence-badge {
  display: inline-flex;
  gap: 5px;
  align-items: center;
  box-sizing: border-box;
  height: 16px;
  padding: 0 5px;
  border: 1px solid var(--color-edge-strong);
  border-radius: 8px;
  background: var(--color-control);
  font-family: Orbitron, sans-serif;
  font-size: 0.5625rem;
  font-weight: 500;
  line-height: 14px;
  white-space: nowrap;
  cursor: default;
  color: var(--color-lifted);

  &__part {
    display: inline-flex;
    gap: 3px;
    align-items: center;
  }
}
</style>
