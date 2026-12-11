import { beforeEach, describe, expect, it, vi } from "vitest";
import { ref } from "vue";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { LocationKindEnum, type LocationStarmapPlace } from "@/services/fyApi";
import type { QuantumRoute } from "@/frontend/utils/quantumRoute";

const motion = ref<"reduce" | "no-preference">("no-preference");

vi.mock("@vueuse/core", async (importOriginal) => ({
  ...(await importOriginal<typeof import("@vueuse/core")>()),
  usePreferredReducedMotion: () => motion,
}));

const { default: RoutePanel } = await import("./RoutePanel.vue");

const place = (id: string): LocationStarmapPlace =>
  ({
    id,
    slug: id,
    name: id,
    kind: LocationKindEnum.STATION,
    position: [0, 0, 0],
  }) as unknown as LocationStarmapPlace;

const leg = (from: string, to: string): QuantumRoute["legs"][number] => ({
  kind: "quantum",
  from: place(from),
  to: place(to),
  systemId: "stanton",
  distance: 1e9,
  spool: 1,
  travel: 1,
  fuel: 0.1,
  refuelAt: null,
});

const route: QuantumRoute = {
  legs: [leg("a", "b"), leg("b", "c"), leg("c", "d")],
  distance: 3e9,
  time: 6,
  fuel: 0.3,
  exceedsTank: false,
};

const mount = (props: { flyingLeg?: number | null; canFly?: boolean } = {}) =>
  mountWithDefaults<typeof RoutePanel>(RoutePanel, {
    props: {
      options: [],
      from: "a",
      to: "d",
      ship: "cutlass-black",
      loadout: null,
      loadoutOptions: [],
      missingLoadout: false,
      loadoutsFailed: false,
      route,
      hasDrive: true,
      loading: false,
      tankSize: null,
      focused: null,
      canFly: true,
      ...props,
    },
  });

const FLY = "[data-test='starmap-route-fly']";

describe("StarmapRoutePanel", () => {
  beforeEach(() => {
    motion.value = "no-preference";
  });

  it("flies the planned route", async () => {
    const wrapper = await mount();

    await wrapper.find(FLY).trigger("click");

    expect(wrapper.emitted("fly")).toHaveLength(1);
  });

  it("stops a flight, and shows how far it has come", async () => {
    const wrapper = await mount({ flyingLeg: 1 });
    const legs = wrapper.findAll("[data-test='starmap-route-legs'] li");

    expect(legs.map((entry) => entry.classes().slice(1))).toEqual([
      ["starmap-route__leg--flown"],
      ["starmap-route__leg--flying"],
      [],
    ]);

    await wrapper.find(FLY).trigger("click");

    expect(wrapper.emitted("stop")).toHaveLength(1);
  });

  it("offers no flight to a reader who wants less motion", async () => {
    motion.value = "reduce";

    expect((await mount()).find(FLY).exists()).toBe(false);
  });

  it("offers no flight without a map", async () => {
    expect((await mount({ canFly: false })).find(FLY).exists()).toBe(false);
  });
});
