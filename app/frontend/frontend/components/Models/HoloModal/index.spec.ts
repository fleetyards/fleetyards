import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { afterEach, describe, expect, it, vi } from "vitest";
import type { Model } from "@/services/fyApi";

vi.mock("@/shared/components/HoloViewer/Modal/index.vue", () => ({
  default: {
    name: "HoloViewerModal",
    props: { models: Array, suspended: Boolean },
    emits: ["unavailable"],
    template:
      "<div><slot name='groups' /><slot name='controls' /><slot name='viewer' /></div>",
  },
}));

const loadout = vi.hoisted(() => ({ available: false, shown: false }));

vi.mock("@/frontend/composables/useLoadoutHolo", () => ({
  useLoadoutHolo: () => ({
    loadoutHolo: ref(loadout.shown),
    loadoutHoloAvailable: computed(() => loadout.available),
    loadoutHoloShown: computed(() => loadout.shown),
    toggleLoadoutHolo: vi.fn(),
  }),
}));

vi.mock("@/frontend/components/Models/LoadoutHolo/index.vue", () => ({
  default: {
    name: "ModelLoadoutHolo",
    props: { modelSlug: String },
    template: "<div />",
  },
}));

vi.mock("@/frontend/components/Models/ViewInArBtn/index.vue", () => ({
  default: {
    name: "ViewInArBtn",
    props: { model: Object, active: Boolean, displayedHoloUrl: String },
    emits: ["quickLook", "quickLookEnd"],
    template: "<button />",
  },
}));

const { default: HoloModal } = await import("./index.vue");

const HOLO = "https://fleetyards.test/files/holo.glb";

const model = {
  slug: "sabre-raven",
  holoToScale: true,
  metrics: { length: 40, fleetchartOffsetLength: 40 },
  media: { holo: { url: HOLO } },
} as Model;

describe("ModelHoloModal", () => {
  afterEach(() => {
    loadout.available = false;
    loadout.shown = false;
  });

  it("draws the loadout holo where the ship has one and it is picked", async () => {
    loadout.available = true;
    loadout.shown = true;

    const wrapper = await mountWithDefaults<typeof HoloModal>(HoloModal, {
      props: { model },
    });

    expect(
      wrapper.find("[data-test='model-holo-modal-loadout']").exists(),
    ).toBe(true);
    expect(
      wrapper.findComponent({ name: "ModelLoadoutHolo" }).props("modelSlug"),
    ).toBe("sabre-raven");
  });

  it("offers no loadout holo for a ship without one", async () => {
    const wrapper = await mountWithDefaults<typeof HoloModal>(HoloModal, {
      props: { model },
    });

    expect(
      wrapper.find("[data-test='model-holo-modal-loadout']").exists(),
    ).toBe(false);
    expect(wrapper.findComponent({ name: "ModelLoadoutHolo" }).exists()).toBe(
      false,
    );
  });

  it("offers AR for the holo it shows", async () => {
    const wrapper = await mountWithDefaults<typeof HoloModal>(HoloModal, {
      props: { model },
    });

    const ar = wrapper.findComponent({ name: "ViewInArBtn" });

    expect(ar.props("active")).toBe(true);
    expect(ar.props("displayedHoloUrl")).toBe(HOLO);
  });

  it("takes the 3D view down while Quick Look converts the holo", async () => {
    const wrapper = await mountWithDefaults<typeof HoloModal>(HoloModal, {
      props: { model },
    });

    const viewer = () => wrapper.findComponent({ name: "HoloViewerModal" });
    const ar = wrapper.findComponent({ name: "ViewInArBtn" });

    ar.vm.$emit("quickLook");
    await nextTick();

    expect(viewer().props("suspended")).toBe(true);

    ar.vm.$emit("quickLookEnd");
    await nextTick();

    expect(viewer().props("suspended")).toBe(false);
  });
});
