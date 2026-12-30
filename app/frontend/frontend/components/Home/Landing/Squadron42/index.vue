<script lang="ts">
export default {
  name: "HomeLandingSquadron42",
};
</script>

<script lang="ts" setup>
import LandingSection from "@/frontend/components/Home/Landing/Section/index.vue";
import { BtnSizesEnum } from "@/shared/components/base/Btn/types";
import {
  SQUADRON_42_STEAM_URL,
  SQUADRON_42_URL,
  useSquadron42Countdown,
} from "@/frontend/composables/useSquadron42Countdown";
import { useI18n } from "@/shared/composables/useI18n";
import badge from "@/images/squadron-42/badge.webp";
import hangarArt from "@/images/squadron-42/hangar.webp";

const { t } = useI18n();

const { isVisible, isLaunchDay, isReleased, clock, releaseDate } =
  useSquadron42Countdown();

const cells = computed(() =>
  (["days", "hours", "minutes", "seconds"] as const).map((unit) => ({
    unit,
    value:
      unit === "days"
        ? String(clock.value.days)
        : String(clock.value[unit]).padStart(2, "0"),
  })),
);
</script>

<template>
  <LandingSection
    v-if="isVisible"
    :image="hangarArt"
    showcase
    class="squadron-42"
    data-test="home-landing-squadron-42"
  >
    <div class="squadron-42__content">
      <div class="squadron-42__intro">
        <img
          :src="badge"
          alt="Squadron 42"
          class="squadron-42__badge"
          width="168"
          height="148"
        />
        <div class="squadron-42__text">
          <span class="squadron-42__micro">
            {{
              isReleased
                ? t("home.squadron42.outNowOnPc")
                : t("home.squadron42.releaseOnPc", { date: releaseDate })
            }}
          </span>
          <h2 class="squadron-42__title">{{ t("home.squadron42.title") }}</h2>
          <div class="squadron-42__actions">
            <Btn
              :href="SQUADRON_42_STEAM_URL"
              target="_blank"
              :size="BtnSizesEnum.MD"
            >
              <i class="fa-brands fa-steam" />
              {{
                isReleased
                  ? t("home.squadron42.viewOnSteam")
                  : t("home.squadron42.wishlist")
              }}
            </Btn>
            <a
              :href="SQUADRON_42_URL"
              target="_blank"
              rel="noopener"
              class="squadron-42__link"
            >
              {{ t("home.squadron42.trailer") }}
              <i class="fa-light fa-chevron-right" />
            </a>
          </div>
        </div>
      </div>

      <div
        v-if="!isLaunchDay && !isReleased"
        class="squadron-42__clock"
        role="timer"
        :aria-label="t('home.squadron42.timer')"
        data-test="squadron-42-clock"
      >
        <div v-for="cell in cells" :key="cell.unit" class="squadron-42__cell">
          <span class="squadron-42__value">{{ cell.value }}</span>
          <span class="squadron-42__micro">
            {{ t(`home.squadron42.units.${cell.unit}`) }}
          </span>
        </div>
      </div>
    </div>
  </LandingSection>
</template>

<style lang="scss" scoped>
.squadron-42 {
  --landing-art-position: 60% 40%;
}

.squadron-42__content {
  display: flex;
  flex-wrap: wrap;
  align-items: flex-end;
  justify-content: space-between;
  gap: 32px;
}

.squadron-42__intro {
  display: flex;
  align-items: center;
  gap: 28px;
}

.squadron-42__badge {
  flex: none;
  width: 168px;
  height: auto;
}

.squadron-42__text {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  gap: 14px;
}

.squadron-42__micro {
  color: var(--color-text, #c8c8c8);
  font-family: "Orbitron", sans-serif;
  font-size: 0.6875rem;
  letter-spacing: 0.16em;
  text-transform: uppercase;
}

.squadron-42__title {
  margin: 0;
  color: #fff;
  font-size: 2.375rem;
  font-weight: 600;
  line-height: 1.18;
  letter-spacing: -0.01em;
}

.squadron-42__actions {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 20px;
}

.squadron-42__link {
  color: var(--color-text, #c8c8c8);
  font-size: 0.9375rem;

  &:hover,
  &:focus-visible {
    color: #fff;
  }
}

.squadron-42__clock {
  display: flex;
}

// As wide as its widest figure: Orbitron's digits differ in width, and the
// clock would shift with every second.
.squadron-42__cell {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 10px;
  min-width: 128px;

  & + & {
    border-left: 1px solid var(--color-edge-soft, #7a828847);
  }
}

.squadron-42__value {
  color: #fff;
  font-family: "Orbitron", sans-serif;
  font-size: 3.5rem;
  line-height: 1;
}

@media (max-width: 767px) {
  .squadron-42 {
    --landing-art-position: 56% 50%;
  }

  .squadron-42__content {
    flex-flow: column;
    align-items: center;
    gap: 18px;
    text-align: center;
  }

  // One column of its own, so the clock can stand between title and buttons.
  .squadron-42__intro,
  .squadron-42__text {
    display: contents;
  }

  .squadron-42__badge {
    width: 108px;
  }

  .squadron-42__title {
    font-size: 1.625rem;
  }

  .squadron-42__actions {
    flex-direction: column;
    order: 1;
  }

  .squadron-42__clock {
    width: 100%;
    max-width: 360px;
  }

  .squadron-42__cell {
    flex: 1;
    min-width: 0;
  }

  .squadron-42__value {
    font-size: 1.875rem;
  }

  .squadron-42__cell .squadron-42__micro {
    font-size: 0.625rem;
    letter-spacing: 0.06em;
  }
}
</style>
