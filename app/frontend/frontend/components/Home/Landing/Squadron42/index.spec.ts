import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { ref } from "vue";
import Component from "./index.vue";

const isVisible = ref(true);
const isLaunchDay = ref(false);
const isReleased = ref(false);

vi.mock("@/frontend/composables/useSquadron42Countdown", async () => ({
  ...(await vi.importActual<Record<string, unknown>>(
    "@/frontend/composables/useSquadron42Countdown",
  )),
  useSquadron42Countdown: () => ({
    isVisible,
    isLaunchDay,
    isReleased,
    daysLeft: ref(183),
    clock: ref({ days: 182, hours: 1, minutes: 2, seconds: 3 }),
    releaseDate: ref("June 30, 2027"),
  }),
}));

// jsdom has no matchMedia, which the section asks for reduced motion. Reduced
// also spares it the IntersectionObserver jsdom lacks.
vi.stubGlobal("matchMedia", () => ({
  matches: true,
  addEventListener: vi.fn(),
  removeEventListener: vi.fn(),
}));

describe("HomeLandingSquadron42", () => {
  beforeEach(() => {
    isVisible.value = true;
    isLaunchDay.value = false;
    isReleased.value = false;
  });

  it("counts down to the release", async () => {
    const subject = await mountWithDefaults(Component);

    expect(subject.find('[data-test="squadron-42-clock"]').text()).toMatch(
      /^182\s*Days\s*01\s*Hours\s*02\s*Minutes\s*03\s*Seconds$/,
    );
    expect(subject.text()).toContain("June 30, 2027 on PC");
    expect(subject.text()).toContain("Wishlist on Steam");
  });

  it("stops the clock on the day without calling it out", async () => {
    isLaunchDay.value = true;
    const subject = await mountWithDefaults(Component);

    expect(subject.find('[data-test="squadron-42-clock"]').exists()).toBe(
      false,
    );
    expect(subject.text()).toContain("June 30, 2027 on PC");
    expect(subject.text()).not.toContain("Out now");
  });

  it("says it is out once released", async () => {
    isReleased.value = true;
    const subject = await mountWithDefaults(Component);

    expect(subject.find('[data-test="squadron-42-clock"]').exists()).toBe(
      false,
    );
    expect(subject.text()).toContain("Out now on PC");
    expect(subject.text()).toContain("View on Steam");
  });

  it("renders nothing while there is nothing to announce", async () => {
    isVisible.value = false;
    const subject = await mountWithDefaults(Component);

    expect(
      subject.find('[data-test="home-landing-squadron-42"]').exists(),
    ).toBe(false);
  });
});
