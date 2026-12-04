import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { describe, expect, it, vi } from "vitest";
import type { Ref } from "vue";
import Component from "./log.vue";
import FormToggle from "@/shared/components/base/FormToggle/index.vue";
import type {
  NullableGameChannelEnum,
  Vehicle,
  VehicleLogEntry,
  VehicleLogEntrySourceEnum,
} from "@/services/fyApi";

const entry = (
  id: string,
  loggedAt: string,
  isPublic: boolean,
  source: VehicleLogEntrySourceEnum = "manual",
  channel: NullableGameChannelEnum | null = null,
): VehicleLogEntry => ({
  id,
  title: id,
  body: null,
  loggedAt,
  public: isPublic,
  source,
  channel,
  createdAt: loggedAt,
  updatedAt: loggedAt,
});

const { useVehicleLogEntries } = vi.hoisted(() => ({
  useVehicleLogEntries: vi.fn(),
}));

vi.mock("@/services/fyApi", async (importOriginal) => ({
  ...(await importOriginal<typeof import("@/services/fyApi")>()),
  useVehicleLogEntries,
}));

useVehicleLogEntries.mockImplementation(() => ({
  data: ref([
    entry("Four years", "2026-10-11T20:00:00Z", true),
    entry("Checkmate", "2025-11-02T00:10:00Z", false, "game_sync", "ptu"),
    entry("Pyro", "2025-03-09T18:20:00Z", true, "game_sync", "live"),
  ]),
  isLoading: ref(false),
}));

const vehicle = {
  id: "vehicle-1",
  public: true,
  wanted: false,
  logEntriesPublicByDefault: false,
} as Vehicle;

const mount = (overrides: Partial<Vehicle> = {}) =>
  mountWithDefaults(Component, {
    props: { vehicle: { ...vehicle, ...overrides } },
  });

const titles = (wrapper: Awaited<ReturnType<typeof mount>>) =>
  wrapper
    .findAll('[data-test="vehicle-log-entry"] h3')
    .map((title) => title.text());

describe("HangarVehicleLogPage", () => {
  it("tells the log in years, newest first", async () => {
    const wrapper = await mount();

    expect(
      wrapper.findAll(".vehicle-log__year-title").map((year) => year.text()),
    ).toEqual(["2026", "2025"]);
    expect(titles(wrapper)).toEqual(["Four years", "Checkmate", "Pyro"]);
  });

  it("narrows the log to the public entries", async () => {
    const wrapper = await mount();

    await wrapper
      .find('[data-test="vehicle-log-filter-public"]')
      .trigger("click");

    expect(titles(wrapper)).toEqual(["Four years", "Pyro"]);
  });

  it("narrows the log to the private entries", async () => {
    const wrapper = await mount();

    await wrapper
      .find('[data-test="vehicle-log-filter-private"]')
      .trigger("click");

    expect(titles(wrapper)).toEqual(["Checkmate"]);
  });

  it("keeps a wishlist ship's entries readable and removable, but closed to new ones", async () => {
    const wrapper = await mount({ wanted: true });

    expect(titles(wrapper)).toEqual(["Four years", "Checkmate", "Pyro"]);
    expect(wrapper.find('[data-test="vehicle-log-add"]').exists()).toBe(false);
    expect(wrapper.find('[data-test="vehicle-log-entry-edit"]').exists()).toBe(
      false,
    );
    expect(
      wrapper.find('[data-test="vehicle-log-public-default"]').exists(),
    ).toBe(false);
    expect(
      wrapper.find('[data-test="vehicle-log-entry-remove"]').exists(),
    ).toBe(true);
  });

  it("marks the entries synced from the game and the ones from a test build", async () => {
    const wrapper = await mount();
    const entries = wrapper.findAll('[data-test="vehicle-log-entry"]');

    expect(
      entries.map((item) =>
        item.find('[data-test="vehicle-log-entry-game"]').exists(),
      ),
    ).toEqual([false, true, true]);
    expect(
      entries.map((item) =>
        item.find('[data-test="vehicle-log-entry-channel"]').exists()
          ? item.find('[data-test="vehicle-log-entry-channel"]').text()
          : null,
      ),
    ).toEqual([null, "PTU", null]);
  });

  it("asks for the test build sessions only once they are switched on", async () => {
    const wrapper = await mount();
    const params = useVehicleLogEntries.mock.lastCall?.[1] as Ref<object>;

    expect(params.value).toEqual({});

    const toggle = wrapper
      .findAllComponents(FormToggle)
      .find((item) => item.props("name") === "includeTestChannels");

    toggle?.vm.$emit("update:modelValue", true);
    await nextTick();

    expect(params.value).toEqual({ includeTestChannels: true });
  });
});
