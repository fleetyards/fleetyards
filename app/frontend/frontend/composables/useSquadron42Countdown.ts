import { useIntervalFn, useNow } from "@vueuse/core";
import { FeatureFlagName } from "@/services/fyApi";
import { useFeatures } from "@/frontend/composables/useFeatures";
import { useI18n } from "@/shared/composables/useI18n";

const SECOND = 1000;
const MINUTE = 60 * SECOND;
const HOUR = 60 * MINUTE;
const DAY = 24 * HOUR;

// Only the day is announced, not the hour, so it counts to the day's start.
export const SQUADRON_42_RELEASE = Date.UTC(2027, 5, 30);

// How long after the release it is still news.
const SHOWN_AFTER_RELEASE = 14 * DAY;

export const SQUADRON_42_URL = "https://squadron42.com/";
export const SQUADRON_42_STEAM_URL =
  "https://store.steampowered.com/app/4045720/Squadron_42/";

export function useSquadron42Countdown() {
  const { isFeatureEnabled } = useFeatures();
  const { currentLocale } = useI18n();

  const now = useNow({
    scheduler: (tick) => useIntervalFn(tick, SECOND),
  });

  const left = computed(() =>
    Math.max(0, SQUADRON_42_RELEASE - now.value.getTime()),
  );

  // The hour being unknown, the day itself can only say that it has come. It is
  // out once that day is over.
  const isLaunchDay = computed(
    () => left.value === 0 && now.value.getTime() < SQUADRON_42_RELEASE + DAY,
  );

  const isReleased = computed(
    () => now.value.getTime() >= SQUADRON_42_RELEASE + DAY,
  );

  const isVisible = computed(
    () =>
      isFeatureEnabled(FeatureFlagName.SQUADRON_42_COUNTDOWN) &&
      now.value.getTime() < SQUADRON_42_RELEASE + SHOWN_AFTER_RELEASE,
  );

  // On its own a day that has begun still counts, so the eve reads "1 day"
  // rather than "0 days".
  const daysLeft = computed(() => Math.ceil(left.value / DAY));

  const clock = computed(() => ({
    days: Math.floor(left.value / DAY),
    hours: Math.floor((left.value % DAY) / HOUR),
    minutes: Math.floor((left.value % HOUR) / MINUTE),
    seconds: Math.floor((left.value % MINUTE) / SECOND),
  }));

  // In UTC, or a reader west of it would see the day before.
  const releaseDate = computed(() =>
    new Intl.DateTimeFormat(currentLocale(), {
      dateStyle: "long",
      timeZone: "UTC",
    }).format(SQUADRON_42_RELEASE),
  );

  return {
    isVisible,
    isLaunchDay,
    isReleased,
    daysLeft,
    clock,
    releaseDate,
  };
}
