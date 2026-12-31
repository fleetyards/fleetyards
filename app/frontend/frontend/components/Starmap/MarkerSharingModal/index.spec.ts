import { beforeEach, describe, expect, it, vi } from "vitest";
import { flushPromises } from "@vue/test-utils";
import { ref } from "vue";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { type Marker } from "@/services/fyApi";

const share = vi.fn();
const emit = vi.fn();
const displayAlert = vi.fn();
const currentSquad = ref<object | string>("");

vi.mock("@/services/fyApi", () => ({
  getMarkersQueryKey: () => ["markers"],
  useCurrentSquad: () => ({ data: currentSquad, isSuccess: ref(true) }),
  useShareMarker: () => ({ mutateAsync: share, isPending: ref(false) }),
}));

vi.mock("@/shared/composables/useComlink", () => ({
  useComlink: () => ({ emit, on: vi.fn(), off: vi.fn() }),
}));

vi.mock("@/shared/composables/useAppNotifications", () => ({
  useAppNotifications: () => ({ displaySuccess: vi.fn(), displayAlert }),
}));

const Component = (await import("./index.vue")).default;

const alpha = { id: "f1", name: "Alpha", slug: "alpha" };
const bravo = { id: "f2", name: "Bravo", slug: "bravo" };

const mount = (attrs: Partial<Marker> = {}) =>
  mountWithDefaults<typeof Component>(Component, {
    props: {
      marker: {
        id: "m1",
        name: "Loot cave",
        squad: false,
        friends: false,
        fleets: [alpha],
        ...attrs,
      } as Marker,
      fleets: [alpha, bravo],
      friendCount: 3,
    },
  });

type Wrapper = Awaited<ReturnType<typeof mount>>;

const toggle = (wrapper: Wrapper, name: string) =>
  wrapper.find<HTMLInputElement>(`[data-test='toggle-${name}']`);

const save = async (wrapper: Wrapper) => {
  await wrapper.find("form").trigger("submit");
  await flushPromises();
};

describe("StarmapMarkerSharingModal", () => {
  beforeEach(() => {
    vi.clearAllMocks();
    share.mockResolvedValue({});
    currentSquad.value = { code: "AAAAAA" };
  });

  it("starts with who sees it now", async () => {
    const wrapper = await mount({ friends: true });

    expect(toggle(wrapper, "squad").element.checked).toBe(false);
    expect(toggle(wrapper, "friends").element.checked).toBe(true);
    expect(toggle(wrapper, "fleet-alpha").element.checked).toBe(true);
    expect(toggle(wrapper, "fleet-bravo").element.checked).toBe(false);
  });

  it("shares with exactly those chosen, and closes", async () => {
    const wrapper = await mount();

    await toggle(wrapper, "squad").setValue(true);
    await toggle(wrapper, "friends").setValue(true);
    await toggle(wrapper, "fleet-alpha").setValue(false);
    await toggle(wrapper, "fleet-bravo").setValue(true);
    expect(share).not.toHaveBeenCalled();
    await save(wrapper);

    expect(share).toHaveBeenCalledWith({
      id: "m1",
      data: { squad: true, friends: true, fleetIds: ["f2"] },
    });
    expect(emit).toHaveBeenCalledWith("close-modal", true);
  });

  it("offers no squad to somebody who is in none", async () => {
    currentSquad.value = "";
    const wrapper = await mount({ squad: true });

    expect(toggle(wrapper, "squad").element.disabled).toBe(true);
    await save(wrapper);

    expect(share.mock.lastCall?.[0].data.squad).toBe(false);
  });

  it("says why it was refused, and stays open", async () => {
    share.mockRejectedValue({
      response: { data: { message: "You can share at most 50 markers." } },
    });
    const wrapper = await mount();
    await save(wrapper);

    expect(displayAlert).toHaveBeenCalledWith({
      text: "You can share at most 50 markers.",
    });
    expect(emit).not.toHaveBeenCalledWith("close-modal", true);
  });
});
