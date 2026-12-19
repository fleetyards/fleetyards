import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import type { VueWrapper } from "@vue/test-utils";
import { flushPromises } from "@vue/test-utils";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import type { Squad } from "@/services/fyApi";

const {
  current,
  joinMutate,
  leaveMutate,
  refetch,
  subscription,
  displayAlert,
} = vi.hoisted(() => {
  // eslint-disable-next-line @typescript-eslint/no-require-imports
  const vue = require("vue");

  return {
    current: vue.ref(undefined),
    joinMutate: vi.fn(),
    leaveMutate: vi.fn(),
    refetch: vi.fn(),
    subscription: {
      options: undefined as
        | undefined
        | {
            params?: () => Record<string, string>;
            received?: (data: unknown) => void;
            enabled?: { value: boolean };
          },
    },
    displayAlert: vi.fn(),
  };
});

const mutation = (mutateAsync = vi.fn()) => ({
  mutateAsync,
  isPending: { value: false },
});

vi.mock("@/services/fyApi", async (importOriginal) => ({
  ...(await importOriginal<object>()),
  useCurrentSquad: () => ({
    data: current,
    isLoading: computed(() => false),
    refetch,
  }),
  useCreateSquad: () => mutation(),
  useJoinSquad: () => mutation(joinMutate),
  useLeaveSquad: () => mutation(leaveMutate),
}));

vi.mock("@/shared/composables/useSubscription", () => ({
  useSubscription: (options: typeof subscription.options) => {
    subscription.options = options;

    return { subscribe: vi.fn(), unsubscribe: vi.fn() };
  },
}));

vi.mock("@/shared/composables/useAppNotifications", () => ({
  useAppNotifications: () => ({ displayAlert, displaySuccess: vi.fn() }),
}));

import SquadPage from "./squad.vue";

const kaori = { id: "u-kaori", username: "Kaori_Vance" };

const squad: Squad = {
  code: "K7QX2M",
  createdById: kaori.id,
  createdAt: new Date().toISOString(),
  expiresAt: null,
  members: [{ user: kaori, status: null, at: null }],
};

let wrapper: VueWrapper | undefined;

// Copying the code and leaving sit in the app's header.
beforeEach(() => {
  document.body.innerHTML = '<div id="header-right"></div>';
});

afterEach(() => {
  wrapper?.unmount();
  wrapper = undefined;
  current.value = undefined;
  subscription.options = undefined;
  joinMutate.mockReset();
  leaveMutate.mockReset();
  refetch.mockReset();
  displayAlert.mockReset();
});

describe("squad page", () => {
  it("offers to create or join a squad when the user is in none", async () => {
    wrapper = await mountWithDefaults(SquadPage);

    expect(wrapper.find('[data-test="squad-start"]').exists()).toBe(true);
    expect(wrapper.find('[data-test="squad-create"]').exists()).toBe(true);
    expect(wrapper.find('[data-test="squad-join"]').exists()).toBe(true);
    expect(subscription.options?.enabled?.value).toBe(false);
  });

  it("subscribes to the squad's code and shows who went down", async () => {
    current.value = squad;
    wrapper = await mountWithDefaults(SquadPage);

    expect(wrapper.find('[data-test="squad-code"]').text()).toBe("K7QX2M");
    expect(subscription.options?.enabled?.value).toBe(true);
    expect(subscription.options?.params?.()).toEqual({ code: "K7QX2M" });

    subscription.options?.received?.({
      type: "status",
      user: kaori,
      status: {
        condition: "downed",
        since: new Date().toISOString(),
        health: { current: 8, max: 100 },
        location: { id: "station", displayName: "Nyx I" },
      },
      at: new Date().toISOString(),
    });
    await flushPromises();

    expect(wrapper.find('[data-test="squad-incident"]').text()).toContain(
      "Kaori_Vance is down at Nyx I",
    );
    expect(
      wrapper.find('[data-test="squad-activity-downed"]').text(),
    ).toContain("Kaori_Vance went down at Nyx I");
    expect(wrapper.find('[data-test="squad-need-help"]').text()).toBe("1");
  });

  it("asks for the current squad again after leaving", async () => {
    current.value = squad;
    leaveMutate.mockResolvedValue(undefined);
    wrapper = await mountWithDefaults(SquadPage);

    document
      .querySelector<HTMLElement>('#header-right [data-test="squad-leave"]')
      ?.click();
    await flushPromises();

    expect(leaveMutate).toHaveBeenCalledWith({ code: "K7QX2M" });
    expect(refetch).toHaveBeenCalled();
  });

  it("says an unknown code names no squad", async () => {
    joinMutate.mockRejectedValue({ response: { status: 404 } });
    wrapper = await mountWithDefaults(SquadPage);

    await wrapper.find('[data-test="squad-join"] input').setValue("k7qx 2m");
    await wrapper.find('[data-test="squad-join"]').trigger("submit");
    await flushPromises();

    expect(joinMutate).toHaveBeenCalledWith({ code: "K7QX2M" });
    expect(displayAlert).toHaveBeenCalledWith({
      text: "No squad has this code. It may have expired.",
    });
  });
});
