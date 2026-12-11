import { flushPromises, mount } from "@vue/test-utils";
import type { Model } from "@/services/fyApi";

const state = vi.hoisted(() => ({
  arrival: undefined as unknown,
  travelling: undefined as unknown,
  pending: undefined as unknown,
  route: { name: "ship", params: { slug: "carrack" } },
}));

const endArrival = vi.hoisted(() => vi.fn());

vi.mock("@/frontend/composables/useShipArrival", () => ({
  endArrival,
  useShipArrival: () => ({
    arrival: state.arrival,
    travelling: state.travelling,
  }),
}));

vi.mock("@/services/fyApi", async (original) => ({
  ...(await original<typeof import("@/services/fyApi")>()),
  useModel: () => ({ data: ref(), isPending: state.pending }),
}));

vi.mock("vue-router", async (original) => ({
  ...(await original<typeof import("vue-router")>()),
  useRoute: () => state.route,
}));

import ShipRoute from "./[slug].vue";

const model = { slug: "carrack", name: "Carrack" } as Model;

const mountPage = () => mount(ShipRoute, { shallow: true });

const shown = (wrapper: ReturnType<typeof mountPage>) => ({
  arrival: wrapper.findComponent({ name: "ShipDetailArrival" }).exists(),
  page: wrapper.findComponent({ name: "AsyncData" }).exists(),
});

describe("ships/[slug]", () => {
  beforeEach(() => {
    state.arrival = ref({ model, picture: "/carrack.webp" });
    state.travelling = ref(false);
    state.pending = ref(true);
    state.route.name = "ship";
    endArrival.mockClear();
  });

  it("shows the ship as its card knew it until the page has loaded", async () => {
    const wrapper = mountPage();

    expect(shown(wrapper)).toEqual({ arrival: true, page: false });

    (state.pending as Ref<boolean>).value = false;
    await flushPromises();

    expect(shown(wrapper)).toEqual({ arrival: false, page: true });
  });

  it("stays put for a card still on its way to a loaded page", async () => {
    (state.pending as Ref<boolean>).value = false;
    (state.travelling as Ref<boolean>).value = true;
    const wrapper = mountPage();

    expect(shown(wrapper).arrival).toBe(true);

    (state.travelling as Ref<boolean>).value = false;
    await flushPromises();

    expect(shown(wrapper)).toEqual({ arrival: false, page: true });
  });

  it("loads as before without a card, and for another ship's card", () => {
    (state.arrival as Ref).value = undefined;
    expect(shown(mountPage())).toEqual({ arrival: false, page: true });

    (state.arrival as Ref).value = {
      model: { ...model, slug: "idris-p" },
      picture: "/idris.webp",
    };
    expect(shown(mountPage())).toEqual({ arrival: false, page: true });
  });

  it("loads as before on the ship's other pages", () => {
    state.route.name = "ship-images";

    expect(shown(mountPage())).toEqual({ arrival: false, page: true });
  });

  it("forgets the card once the page is left", () => {
    mountPage().unmount();

    expect(endArrival).toHaveBeenCalledWith("carrack");
  });
});
