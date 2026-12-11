import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { ref } from "vue";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import type { Raffle } from "@/services/fyApi";

const motion = ref<"reduce" | "no-preference">("no-preference");
const entrants = ref<{ items: { username: string }[] }>();
const failed = ref(false);
const placeholder = ref(false);

vi.mock("@vueuse/core", async (importOriginal) => ({
  ...(await importOriginal<typeof import("@vueuse/core")>()),
  usePreferredReducedMotion: () => motion,
}));

vi.mock("@/services/fyApi", async (importOriginal) => ({
  ...(await importOriginal<typeof import("@/services/fyApi")>()),
  useRaffleEntrants: () => ({
    data: entrants,
    isError: failed,
    isPlaceholderData: placeholder,
  }),
}));

const { default: Winners } = await import("./index.vue");
const { default: Reel } = await import("./Reel/index.vue");

const raffle = {
  id: "r1",
  title: "Giveaway",
  entriesCount: 3,
  drawnAt: "2026-12-01T10:00:00Z",
  currentWinner: {
    username: "ada",
    drawPosition: 1,
    wonAt: "2026-12-01T10:00:00Z",
    claimDeadlineAt: "2026-12-04T10:00:00Z",
  },
  forfeitedWinners: [],
} as unknown as Raffle;

const mount = (overrides: Partial<Raffle> = {}) =>
  mountWithDefaults<typeof Winners>(Winners, {
    props: { raffle: { ...raffle, ...overrides } },
  });

describe("RaffleWinners", () => {
  beforeEach(() => {
    localStorage.clear();
    motion.value = "no-preference";
    failed.value = false;
    placeholder.value = false;
    entrants.value = {
      items: [{ username: "ada" }, { username: "ben" }, { username: "cleo" }],
    };
  });

  it("draws the winner for a visitor who has not seen it", async () => {
    const wrapper = await mount();
    const list = () => wrapper.find(".raffle-winners").classes();

    expect(wrapper.findComponent(Reel).props("names")).toContain("ada");
    expect(list()).toContain("raffle-winners--drawing");

    wrapper.findComponent(Reel).vm.$emit("done");
    await nextTick();

    expect(list()).not.toContain("raffle-winners--drawing");
    expect(wrapper.find("[data-test='raffle-winner']").text()).toContain("ada");
  });

  it("is drawn once, then only when asked", async () => {
    (await mount()).findComponent(Reel).vm.$emit("done");
    await nextTick();

    const wrapper = await mount();
    expect(wrapper.findComponent(Reel).exists()).toBe(false);

    await wrapper.find("[data-test='raffle-watch-draw']").trigger("click");
    expect(wrapper.findComponent(Reel).exists()).toBe(true);
  });

  it("draws a winner promoted after a forfeit", async () => {
    (await mount()).findComponent(Reel).vm.$emit("done");
    await nextTick();

    const wrapper = await mount({
      currentWinner: { ...raffle.currentWinner!, username: "ben" },
    });

    expect(wrapper.findComponent(Reel).exists()).toBe(true);
  });

  it("keeps to its names while the entrants are refetched", async () => {
    const wrapper = await mount();
    const names = wrapper.findComponent(Reel).props("names");

    entrants.value = { items: [...entrants.value!.items] };
    await nextTick();

    expect(wrapper.findComponent(Reel).props("names")).toBe(names);
  });

  it("draws from the new raffle's entrants, not the last one's", async () => {
    const wrapper = await mount();
    wrapper.findComponent(Reel).vm.$emit("done");
    placeholder.value = true;

    await wrapper.setProps({
      raffle: {
        ...raffle,
        id: "r2",
        currentWinner: { ...raffle.currentWinner!, username: "dora" },
      },
    });
    expect(wrapper.findComponent(Reel).props("names")).toEqual([]);

    entrants.value = { items: [{ username: "dora" }, { username: "eli" }] };
    placeholder.value = false;
    await nextTick();

    expect(
      new Set(wrapper.findComponent(Reel).props("names") as string[]),
    ).toEqual(new Set(["dora", "eli"]));
  });

  describe("while the entrants do not arrive", () => {
    beforeEach(
      () => void vi.useFakeTimers({ toFake: ["setTimeout", "clearTimeout"] }),
    );
    afterEach(() => void vi.useRealTimers());

    it("names the winner after a while", async () => {
      entrants.value = undefined;
      const mounting = mount();
      await vi.advanceTimersByTimeAsync(0);
      const wrapper = await mounting;
      expect(wrapper.find(".raffle-winners--drawing").exists()).toBe(true);

      await vi.advanceTimersByTimeAsync(4000);

      expect(wrapper.find(".raffle-winners--drawing").exists()).toBe(false);
      expect(wrapper.findComponent(Reel).exists()).toBe(false);
    });
  });

  it.each([
    ["wants less motion", () => (motion.value = "reduce"), {}],
    ["looks at a single entry", () => {}, { entriesCount: 1 }],
    [
      "cannot load the entrants",
      () => {
        entrants.value = undefined;
        failed.value = true;
      },
      {},
    ],
  ])("names the winner at once for a reader who %s", async (_, set, given) => {
    set();
    const wrapper = await mount(given);

    expect(wrapper.findComponent(Reel).exists()).toBe(false);
    expect(wrapper.find(".raffle-winners--drawing").exists()).toBe(false);
  });
});
