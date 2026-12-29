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

describe("HomeDashboardSquadron42Tile", () => {
  beforeEach(() => {
    isVisible.value = true;
    isLaunchDay.value = false;
    isReleased.value = false;
  });

  it("counts down to the release", async () => {
    const subject = await mountWithDefaults(Component);

    expect(subject.text()).toContain("183 days");
    expect(subject.text()).toContain("Launches June 30, 2027");
  });

  it("names the day itself without calling it out", async () => {
    isLaunchDay.value = true;
    const subject = await mountWithDefaults(Component);

    expect(subject.text()).toContain("Launch day");
    expect(subject.text()).not.toContain("Out now");
  });

  it("says it is out once released", async () => {
    isReleased.value = true;
    const subject = await mountWithDefaults(Component);

    expect(subject.text()).toContain("Out now");
    expect(subject.text()).not.toContain("days");
  });

  it("renders nothing while there is nothing to announce", async () => {
    isVisible.value = false;
    const subject = await mountWithDefaults(Component);

    expect(subject.find('[data-test="home-squadron-42-tile"]').exists()).toBe(
      false,
    );
  });
});
