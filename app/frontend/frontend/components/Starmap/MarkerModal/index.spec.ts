import { beforeEach, describe, expect, it, vi } from "vitest";
import { flushPromises } from "@vue/test-utils";
import { max, required } from "@vee-validate/rules";
import { defineRule } from "vee-validate";
import { ref } from "vue";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { type Marker } from "@/services/fyApi";

defineRule("required", required);
defineRule("max", max);

const update = vi.fn();
const emit = vi.fn();
const displayAlert = vi.fn();

vi.mock("@/services/fyApi", async (importOriginal) => ({
  ...(await importOriginal<typeof import("@/services/fyApi")>()),
  useUpdateMarker: () => ({ mutateAsync: update, isPending: ref(false) }),
}));

vi.mock("@/shared/composables/useComlink", () => ({
  useComlink: () => ({ emit, on: vi.fn(), off: vi.fn() }),
}));

vi.mock("@/shared/composables/useAppNotifications", () => ({
  useAppNotifications: () => ({ displaySuccess: vi.fn(), displayAlert }),
}));

const Component = (await import("./index.vue")).default;

const daymar = "Coordinates: x:-18930539539.5 y:-2610158765.5 z:295200.0";

const saved = {
  id: "6a1f4c1e-5c55-4f0e-9d0c-0f6f3b1f7a11",
  name: "Loot cave",
  note: "two boxes",
  kind: "cave",
  near: "Shubin · Daymar",
  ship: null,
  received: true,
  position: {
    system: "stanton",
    body: "Stanton2b",
    pos: [1, 2, 3],
    at: "2026-12-04T19:38:00Z",
    gameTime: 5,
  },
} as unknown as Marker;

const mount = (props: { marker?: Marker; system?: string } = {}) =>
  mountWithDefaults<typeof Component>(Component, { props });

type Wrapper = Awaited<ReturnType<typeof mount>>;

const fill = async (wrapper: Wrapper, values: Record<string, string>) => {
  for (const [name, value] of Object.entries(values)) {
    await wrapper.find(`input[name='${name}']`).setValue(value);
  }
};

const save = async (wrapper: Wrapper) => {
  await wrapper.find("form").trigger("submit");
  await flushPromises();
  await vi.waitFor(() => undefined);
};

describe("StarmapMarkerModal", () => {
  beforeEach(() => {
    vi.clearAllMocks();
    update.mockResolvedValue({});
  });

  it("adds a marker at the coordinates, and closes", async () => {
    const wrapper = await mount({ system: "pyro" });
    await fill(wrapper, { name: "Cave", note: "dark", coordinates: daymar });
    await save(wrapper);

    await vi.waitFor(() => expect(update).toHaveBeenCalledOnce());
    const { id, data } = update.mock.lastCall![0];
    expect(id).toMatch(/^[0-9a-f-]{36}$/);
    expect(data).toMatchObject({
      name: "Cave",
      note: "dark",
      kind: "spot",
      received: false,
      position: { system: "stanton", body: "Stanton2b" },
    });
    expect(emit).toHaveBeenCalledWith("close-modal", true);
  });

  it("only asks for the system in open space, and starts with the open one", async () => {
    const wrapper = await mount({ system: "pyro" });
    const systems = () =>
      wrapper
        .findAllComponents({ name: "BaseSelect" })
        .filter((select) => select.props("name") === "system");

    await fill(wrapper, { name: "Cave", coordinates: daymar });
    expect(systems()).toHaveLength(0);

    await fill(wrapper, { coordinates: "x:5e9 y:0 z:0" });
    expect(systems()).toHaveLength(1);
    await save(wrapper);

    await vi.waitFor(() => expect(update).toHaveBeenCalledOnce());
    expect(update.mock.lastCall![0].data.position).toMatchObject({
      system: "pyro",
      body: null,
    });
  });

  it("saves nothing without a name or readable coordinates", async () => {
    const wrapper = await mount();
    await fill(wrapper, { name: "Cave", coordinates: "Daymar" });
    await save(wrapper);
    await fill(wrapper, { name: "", coordinates: daymar });
    await save(wrapper);

    expect(update).not.toHaveBeenCalled();
  });

  it("renames one without touching the rest of it", async () => {
    const wrapper = await mount({ marker: saved });
    expect(wrapper.find("input[name='coordinates']").exists()).toBe(false);

    await fill(wrapper, { name: "Empty cave" });
    await save(wrapper);

    await vi.waitFor(() => expect(update).toHaveBeenCalledOnce());
    const { id, name, ...rest } = saved;
    expect(name).toBe("Loot cave");
    expect(update).toHaveBeenCalledWith({
      id,
      data: { ...rest, name: "Empty cave" },
    });
  });

  it("says why it was refused, and stays open", async () => {
    update.mockRejectedValue({
      isAxiosError: true,
      response: {
        data: {
          message: "Not saved",
          errors: [
            {
              attribute: "base",
              messages: [{ message: "You can have at most 500 markers." }],
            },
          ],
        },
      },
    });
    const wrapper = await mount({ marker: saved });
    await save(wrapper);

    await vi.waitFor(() =>
      expect(displayAlert).toHaveBeenCalledWith({
        text: "You can have at most 500 markers.",
      }),
    );
    expect(emit).not.toHaveBeenCalledWith("close-modal", true);
  });
});
