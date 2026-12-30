import { mount } from "@vue/test-utils";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { defineComponent, h } from "vue";
import {
  SQUADRON_42_RELEASE,
  useSquadron42Countdown,
} from "./useSquadron42Countdown";

let enabled = true;

vi.mock("@/frontend/composables/useFeatures", () => ({
  useFeatures: () => ({ isFeatureEnabled: () => enabled }),
}));

vi.mock("@/shared/composables/useI18n", () => ({
  useI18n: () => ({ currentLocale: () => "en" }),
}));

const DAY = 24 * 60 * 60 * 1000;

function countdownAt(time: number) {
  vi.setSystemTime(time);

  let countdown!: ReturnType<typeof useSquadron42Countdown>;

  const wrapper = mount(
    defineComponent({
      setup() {
        countdown = useSquadron42Countdown();
        return () => h("div");
      },
    }),
  );

  return { countdown, wrapper };
}

describe("useSquadron42Countdown", () => {
  beforeEach(() => {
    enabled = true;
    vi.useFakeTimers();
  });

  afterEach(() => {
    vi.useRealTimers();
  });

  it("splits what is left into days, hours, minutes and seconds", () => {
    const { countdown, wrapper } = countdownAt(
      Date.UTC(2027, 5, 27, 20, 58, 57),
    );

    expect(countdown.clock.value).toEqual({
      days: 2,
      hours: 3,
      minutes: 1,
      seconds: 3,
    });
    wrapper.unmount();
  });

  it("ticks", async () => {
    const { countdown, wrapper } = countdownAt(SQUADRON_42_RELEASE - 10_000);

    await vi.advanceTimersByTimeAsync(3000);

    expect(countdown.clock.value.seconds).toBe(7);
    wrapper.unmount();
  });

  it("counts a started day as one that is left", () => {
    const { countdown, wrapper } = countdownAt(SQUADRON_42_RELEASE - 1000);

    expect(countdown.daysLeft.value).toBe(1);
    expect(countdown.isReleased.value).toBe(false);
    wrapper.unmount();
  });

  it("does not call it released before the release day is over", () => {
    const { countdown, wrapper } = countdownAt(SQUADRON_42_RELEASE);

    expect(countdown.isLaunchDay.value).toBe(true);
    expect(countdown.isReleased.value).toBe(false);
    wrapper.unmount();
  });

  it("stays for two weeks after the release and then goes", () => {
    const released = countdownAt(SQUADRON_42_RELEASE + DAY);
    expect(released.countdown.isLaunchDay.value).toBe(false);
    expect(released.countdown.isReleased.value).toBe(true);
    expect(released.countdown.isVisible.value).toBe(true);
    released.wrapper.unmount();

    const over = countdownAt(SQUADRON_42_RELEASE + 14 * DAY);
    expect(over.countdown.isVisible.value).toBe(false);
    over.wrapper.unmount();
  });

  it("names the release day whatever the reader's time zone", () => {
    const { countdown, wrapper } = countdownAt(SQUADRON_42_RELEASE - DAY);

    expect(countdown.releaseDate.value).toBe("June 30, 2027");
    wrapper.unmount();
  });

  it("is hidden while the flag is off", () => {
    enabled = false;
    const { countdown, wrapper } = countdownAt(SQUADRON_42_RELEASE - DAY);

    expect(countdown.isVisible.value).toBe(false);
    wrapper.unmount();
  });
});
