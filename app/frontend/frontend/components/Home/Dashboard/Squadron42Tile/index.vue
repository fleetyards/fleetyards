<script lang="ts">
export default {
  name: "HomeDashboardSquadron42Tile",
};
</script>

<script lang="ts" setup>
import Panel from "@/shared/components/base/Panel/index.vue";
import { PanelVariantsEnum } from "@/shared/components/base/Panel/types";
import {
  SQUADRON_42_URL,
  useSquadron42Countdown,
} from "@/frontend/composables/useSquadron42Countdown";
import { useI18n } from "@/shared/composables/useI18n";
import badge from "@/images/squadron-42/badge.webp";
import hangarArt from "@/images/squadron-42/hangar-small.webp";

const { t } = useI18n();

const { isVisible, isLaunchDay, isReleased, daysLeft, releaseDate } =
  useSquadron42Countdown();

const headline = computed(() => {
  if (isReleased.value) return t("home.squadron42.outNow");
  if (isLaunchDay.value) return t("home.squadron42.launchDay");

  return t("home.squadron42.days", { count: daysLeft.value });
});
</script>

<template>
  <a
    v-if="isVisible"
    :href="SQUADRON_42_URL"
    target="_blank"
    rel="noopener"
    class="squadron-42-tile"
    data-test="home-squadron-42-tile"
  >
    <Panel :variant="PanelVariantsEnum.SLIM" :outer-spacing="false">
      <div
        class="squadron-42-tile__body"
        :style="{ '--squadron-42-art': `url(${hangarArt})` }"
      >
        <div class="squadron-42-tile__text">
          <span class="squadron-42-tile__label">Squadron 42</span>
          <span
            class="squadron-42-tile__value"
            :class="{
              'squadron-42-tile__value--words': isLaunchDay || isReleased,
            }"
          >
            {{ headline }}
          </span>
          <span class="squadron-42-tile__hint">
            {{
              isReleased
                ? t("home.squadron42.trailer")
                : t("home.squadron42.launchesOn", { date: releaseDate })
            }}
          </span>
        </div>
        <img
          :src="badge"
          alt=""
          class="squadron-42-tile__badge"
          width="92"
          height="81"
        />
      </div>
    </Panel>
  </a>
</template>

<style lang="scss" scoped>
.squadron-42-tile {
  display: block;
  min-width: 0;
  color: inherit;
  text-decoration: none;
}

// The picture sits inside the frame, cut to the frame's inner radius, under a
// scrim from the left that keeps the text readable.
.squadron-42-tile__body {
  container-type: inline-size;
  position: relative;
  z-index: 1;
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 16px;
  min-height: 148px;
  padding: 14px 18px;
  box-sizing: border-box;
  border-radius: calc(var(--radius-surface-slim, 12px) - 1px);
  background:
    linear-gradient(
      90deg,
      rgb(0 0 0 / 0.72) 0%,
      rgb(0 0 0 / 0.3) 55%,
      rgb(0 0 0 / 0.1) 100%
    ),
    var(--squadron-42-art) 50% 56% / cover no-repeat;
}

.squadron-42-tile__text {
  display: flex;
  flex-direction: column;
  gap: 2px;
  min-width: 0;
}

.squadron-42-tile__label {
  color: var(--color-text, #c8c8c8);
  font-size: 0.6875rem;
  font-weight: 600;
  letter-spacing: 0.08em;
  text-transform: uppercase;
}

.squadron-42-tile__value {
  color: var(--color-lifted, #eee);
  font-family: "Orbitron", sans-serif;
  font-size: clamp(1.5rem, 11cqi, 2.125rem);
  line-height: 1.2;

  // A single long word in some languages, which cannot wrap beside the badge.
  &--words {
    font-size: clamp(1rem, 6.4cqi, 1.75rem);
  }
}

.squadron-42-tile__hint {
  color: var(--color-text, #c8c8c8);
  font-size: 0.75rem;
}

.squadron-42-tile__badge {
  flex: none;
  width: 92px;
  height: auto;
}
</style>
