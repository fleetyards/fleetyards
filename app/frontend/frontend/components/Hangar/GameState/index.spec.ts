import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { describe, expect, it, vi } from "vitest";
import Component from "./index.vue";
import type { GameState } from "@/services/fyApi";

const { useHangarGameState } = vi.hoisted(() => ({
  useHangarGameState: vi.fn(),
}));

vi.mock("@/services/fyApi", async (importOriginal) => ({
  ...(await importOriginal<typeof import("@/services/fyApi")>()),
  useHangarGameState,
}));

const synced: GameState = {
  uecBalance: 1234567,
  uecBalanceAt: "2026-12-04T19:00:00Z",
  contract: {
    contractId: "c1",
    title: "Deliver cargo",
    giverName: "Covalex",
    currentObjective: "Pick up the crates",
    objectivesCompleted: 2,
    objectivesTotal: 5,
    endsAt: null,
  },
  contractAt: "2026-12-04T19:00:00Z",
};

const empty: GameState = {
  uecBalance: null,
  uecBalanceAt: null,
  contract: null,
  contractAt: null,
};

const mount = async (state: GameState) => {
  useHangarGameState.mockReturnValue({ data: ref(state) });

  return mountWithDefaults(Component);
};

describe("HangarGameState", () => {
  it("shows the synced wallet and the tracked contract with its progress", async () => {
    const wrapper = await mount(synced);

    expect(wrapper.find('[data-test="hangar-game-wallet"]').exists()).toBe(
      true,
    );
    expect(wrapper.find('[data-test="hangar-game-contract"]').text()).toContain(
      "Deliver cargo",
    );
    expect(wrapper.find('[data-test="hangar-game-contract"]').text()).toContain(
      "2/5",
    );
  });

  it("shows nothing for a player who never synced", async () => {
    const wrapper = await mount(empty);

    expect(wrapper.find('[data-test="hangar-game-wallet"]').exists()).toBe(
      false,
    );
    expect(wrapper.find('[data-test="hangar-game-contract"]').exists()).toBe(
      false,
    );
  });
});
