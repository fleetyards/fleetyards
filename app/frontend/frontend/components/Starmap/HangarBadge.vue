<script lang="ts">
export default {
  name: "StarmapHangarBadge",
};
</script>

<script lang="ts" setup>
import { useI18n } from "@/shared/composables/useI18n";
import type { StarmapPeopleLabel } from "./hangar";

interface Props {
  ships: number;
  people?: number;
  markers?: number;
  lastSeen: boolean;
  peopleLabel?: StarmapPeopleLabel;
}

withDefaults(defineProps<Props>(), {
  people: 0,
  markers: 0,
  peopleLabel: "people",
});

const { t } = useI18n();
</script>

<template>
  <!-- On the marker's upper left, clear of a group's count on its right.
       Scene.vue sets how far out as the marker or body grows. -->
  <span class="starmap-hangar-badge" data-test="starmap-hangar-badge">
    <span v-if="ships" class="starmap-hangar-badge__part">
      <i class="fa-duotone fa-rocket" aria-hidden="true" />
      {{ ships }}
      <span class="sr-only">{{
        t("starmap.hangar.ships", { count: ships })
      }}</span>
    </span>
    <span
      v-if="people"
      class="starmap-hangar-badge__part"
      data-test="starmap-people-badge"
    >
      <i class="fa-duotone fa-user-group" aria-hidden="true" />
      {{ people }}
      <span class="sr-only">{{
        t(`starmap.${peopleLabel}.count`, { count: people })
      }}</span>
    </span>
    <span
      v-if="markers"
      class="starmap-hangar-badge__part"
      data-test="starmap-markers-badge"
    >
      <i class="fa-duotone fa-location-dot" aria-hidden="true" />
      {{ markers }}
      <span class="sr-only">{{
        t("starmap.markers.count", { count: markers })
      }}</span>
    </span>
    <span
      v-if="lastSeen"
      class="starmap-hangar-badge__part"
      data-test="starmap-last-seen-badge"
    >
      <i class="fa-duotone fa-user-astronaut" aria-hidden="true" />
      <span class="sr-only">{{ t("starmap.hangar.lastSeen") }}</span>
    </span>
  </span>
</template>

<style lang="scss" scoped>
.starmap-hangar-badge {
  --starmap-hangar-offset: 0px;

  display: flex;
  gap: 5px;
  box-sizing: border-box;
  height: 16px;
  padding: 0 5px;
  border: 1px solid var(--color-edge-strong);
  border-radius: 8px;
  background: var(--color-control);
  transform: translate(
    calc(-50% - var(--starmap-hangar-offset)),
    calc(var(--starmap-hangar-offset) * -1)
  );
  font-family: Orbitron, sans-serif;
  font-size: 0.5625rem;
  font-weight: 500;
  line-height: 14px;
  white-space: nowrap;
  cursor: default;
  // Html sets none on its wrapper, which the badge would inherit: it is
  // hovered for its tooltip.
  pointer-events: auto;
  color: var(--color-lifted);

  &__part {
    display: inline-flex;
    gap: 3px;
    align-items: center;
  }
}
</style>
