import { nextTick, ref } from "vue";
import { createMemoryHistory, createRouter } from "vue-router";
import type { StarmapMark } from "./hangar";
import type { StarmapItem } from "./layout";
import { useComlink } from "@/shared/composables/useComlink";
import { mountWithDefaults } from "@/shared/utils/TestUtils";

const webglAvailable = vi.hoisted(() => vi.fn(() => true));

vi.mock("@/shared/utils/Webgl", () => ({ webglAvailable }));

const mobile = await vi.hoisted(async () => {
  const { ref } = await import("vue");
  return ref(false);
});

vi.mock("@/shared/composables/useMobile", () => ({ useMobile: () => mobile }));

vi.mock("@tresjs/core", () => ({
  TresCanvas: { template: "<div data-test='canvas'><slot /></div>" },
  useLoop: () => ({ onBeforeRender: () => ({ off: () => undefined }) }),
  useTres: () => ({
    camera: { value: undefined },
    controls: { value: null },
    renderer: undefined,
  }),
}));

vi.mock("@tresjs/cientos", () => ({
  OrbitControls: { template: "<div />" },
  Html: { template: "<div />" },
}));

const {
  useHangarStarmap,
  useLocations,
  useLocationStarmap,
  useLocationPeopleAnywhere,
  useMarkers,
  useSubscription,
} = vi.hoisted(() => ({
  useHangarStarmap: vi.fn(),
  useMarkers: vi.fn(),
  useSubscription: vi.fn(),
  useLocations: vi.fn(),
  useLocationStarmap: vi.fn(),
  useLocationPeopleAnywhere: vi.fn(),
}));

vi.mock("@/services/fyApi", async (importOriginal) => ({
  ...(await importOriginal<typeof import("@/services/fyApi")>()),
  useHangarStarmap,
  useLocations,
  useLocationStarmap,
  useLocationPeopleAnywhere,
  useMarkers,
}));

vi.mock("@/shared/composables/useSubscription", () => ({ useSubscription }));

const { LocationKindEnum } = await import("@/services/fyApi");
const { default: Starmap } = await import("./index.vue");
const { default: StarmapScene } = await import("./Scene.vue");
const { default: StarmapRoutePanel } = await import("./RoutePanel.vue");

const stanton = {
  id: "stanton",
  name: "Stanton",
  slug: "stanton",
  kind: LocationKindEnum.SYSTEM,
  parentName: null,
};

const hangar = {
  ships: [
    {
      vehicleId: "v1",
      name: "Jolly Roger",
      modelName: "Cutlass Black",
      modelSlug: "cutlass-black",
      angledView: null,
      locationSyncedAt: "2026-12-04T19:38:00Z",
      location: { ...stanton, id: "lorville", name: "Lorville" },
      path: ["lorville", "hurston", "stanton"],
    },
  ],
  lastSeen: null,
};

const marksOf = (scene: { props: (name: "marks") => unknown }) =>
  scene.props("marks") as Map<string, StarmapMark>;

const people = {
  totalCount: 1,
  people: [
    {
      id: "u1",
      username: "alpha",
      currentLocation: { ...stanton, id: "lorville", name: "Lorville" },
      path: ["lorville", "hurston", "stanton"],
      friend: true,
      fleets: [],
    },
  ],
};

const countsOf = (marks: Map<string, StarmapMark>) =>
  [...marks].map(([key, mark]) => [
    key,
    { ships: mark.ships.length, people: mark.people.length },
  ]);

const mount = async ({
  signedIn = false,
  props = {},
  system,
}: {
  signedIn?: boolean;
  props?: { fleetSlug?: string };
  system?: string;
} = {}) => {
  const router = createRouter({
    history: createMemoryHistory(),
    routes: [{ path: "/", component: { template: "<div />" } }],
  });
  await router.push({ path: "/", query: { system } });

  return mountWithDefaults<typeof Starmap>(Starmap, {
    props,
    plugins: [router],
    initialState: signedIn ? { session: { authenticated: true } } : {},
  });
};

describe("Starmap", () => {
  // The map's view controls go into the app's header.
  beforeEach(() => {
    useHangarStarmap.mockReturnValue({ data: ref(undefined) });
    useMarkers.mockReturnValue({ data: ref(undefined), refetch: vi.fn() });
    useSubscription.mockReset();
    useLocationPeopleAnywhere.mockReturnValue({ data: ref(undefined) });
    useLocationStarmap.mockReturnValue({
      data: ref(undefined),
      isLoading: ref(false),
      isPlaceholderData: ref(false),
      isError: ref(false),
    });
    useLocations.mockReturnValue({
      data: ref({ items: [] }),
      isLoading: ref(false),
    });
    mobile.value = false;
    webglAvailable.mockReturnValue(true);
    document.body.innerHTML = '<div id="header-right"></div>';
  });

  const inHeader = (selector: string) =>
    document.querySelector(`#header-right ${selector}`);

  it("draws the map with its controls where WebGL works", async () => {
    const wrapper = await mount();

    expect(wrapper.find("[data-test='canvas']").exists()).toBe(true);
    expect(inHeader("[data-test='starmap-reset']")).not.toBeNull();
    expect(wrapper.find("[data-test='webgl-fallback']").exists()).toBe(false);
  });

  it("keeps the controls on the map where a phone's header has no room", async () => {
    mobile.value = true;

    const wrapper = await mount();

    expect(inHeader("[data-test='starmap-reset']")).toBeNull();
    expect(wrapper.find("[data-test='starmap-reset']").exists()).toBe(true);
  });

  it("gives the map back on a phone once a route is flown", async () => {
    mobile.value = true;

    const wrapper = await mount();
    await wrapper.find(".starmap__reopen").trigger("click");
    await wrapper.find("[data-test='starmap-tab-route']").trigger("click");
    expect(wrapper.findComponent(StarmapScene).props("covered")).toBe(true);

    wrapper.findComponent(StarmapRoutePanel).vm.$emit("fly");
    await nextTick();

    expect(wrapper.findComponent(StarmapRoutePanel).exists()).toBe(false);
    expect(wrapper.findComponent(StarmapScene).props("covered")).toBe(false);
  });

  it("starts at the systems, with nothing selected", async () => {
    const wrapper = await mount();

    expect(wrapper.text()).toContain("Systems");
    expect(wrapper.find("[data-test='starmap-detail']").exists()).toBe(false);
  });

  it("says so where WebGL is missing, with nothing left to control", async () => {
    webglAvailable.mockReturnValue(false);

    const wrapper = await mount();

    expect(wrapper.find("[data-test='webgl-fallback']").exists()).toBe(true);
    expect(wrapper.find("[data-test='canvas']").exists()).toBe(false);
    expect(inHeader("[data-test='starmap-reset']")).toBeNull();
  });

  describe("with the reader's own ships", () => {
    beforeEach(() => {
      useHangarStarmap.mockReturnValue({ data: ref(hangar) });
      useLocations.mockReturnValue({
        data: ref({ items: [stanton] }),
        isLoading: ref(false),
      });
    });

    it("marks the system their ships are in, with a control to hide them", async () => {
      const wrapper = await mount({ signedIn: true });
      const scene = wrapper.findComponent(StarmapScene);

      expect(countsOf(marksOf(scene))).toEqual([
        ["stanton", { ships: 1, people: 0 }],
      ]);

      (inHeader("[data-test='starmap-hangar-toggle']") as HTMLElement).click();
      await nextTick();

      expect(marksOf(scene).size).toBe(0);
    });

    it("lists the ships in the picked system on its card", async () => {
      const wrapper = await mount({ signedIn: true });
      const scene = wrapper.findComponent(StarmapScene).props("scene") as {
        items: StarmapItem[];
      };
      const system = scene.items.find((item) => item.key === "stanton");

      wrapper.findComponent(StarmapScene).vm.$emit("focus", system);
      await nextTick();

      const held = wrapper.find("[data-test='starmap-held']");
      expect(held.text()).toContain("Jolly Roger");
      expect(held.text()).toContain("Lorville");
    });

    it("offers no ship control to a reader who is not signed in", async () => {
      await mount();

      expect(inHeader("[data-test='starmap-hangar-toggle']")).toBeNull();
    });
  });

  describe("with friends and fleet mates", () => {
    beforeEach(() => {
      useHangarStarmap.mockReturnValue({ data: ref(hangar) });
      useLocationPeopleAnywhere.mockReturnValue({ data: ref(people) });
      useLocations.mockReturnValue({
        data: ref({ items: [stanton] }),
        isLoading: ref(false),
      });
    });

    it("marks the system they are in, with a control to hide them", async () => {
      const wrapper = await mount({ signedIn: true });
      const scene = wrapper.findComponent(StarmapScene);

      expect(countsOf(marksOf(scene))).toEqual([
        ["stanton", { ships: 1, people: 1 }],
      ]);

      (inHeader("[data-test='starmap-people-toggle']") as HTMLElement).click();
      await nextTick();

      expect(countsOf(marksOf(scene))).toEqual([
        ["stanton", { ships: 1, people: 0 }],
      ]);
    });

    it("lists who is in the picked system on its card", async () => {
      const wrapper = await mount({ signedIn: true });
      const scene = wrapper.findComponent(StarmapScene).props("scene") as {
        items: StarmapItem[];
      };
      const system = scene.items.find((item) => item.key === "stanton");

      wrapper.findComponent(StarmapScene).vm.$emit("focus", system);
      await nextTick();

      expect(wrapper.find("[data-test='starmap-people']").text()).toContain(
        "alpha",
      );
    });

    it("shows a fleet's members alone on the fleet's map", async () => {
      const wrapper = await mount({
        signedIn: true,
        props: { fleetSlug: "ninetails" },
      });
      const scene = wrapper.findComponent(StarmapScene);

      expect(useLocationPeopleAnywhere.mock.lastCall?.[0].value).toEqual({
        limit: 200,
        fleetSlug: "ninetails",
      });
      expect(countsOf(marksOf(scene))).toEqual([
        ["stanton", { ships: 0, people: 1 }],
      ]);
      expect(scene.props("peopleLabel")).toBe("members");
      expect(inHeader("[data-test='starmap-hangar-toggle']")).toBeNull();
    });
  });

  describe("with markers saved in game", () => {
    const refetch = vi.fn();

    const saved = (id: string, extra = {}) => ({
      id,
      name: id,
      note: "",
      kind: "cave",
      near: null,
      ship: null,
      received: false,
      squad: false,
      friends: false,
      fleets: [],
      position: {
        system: "stanton",
        body: "Stanton1",
        pos: [1, 2, 3],
        at: "2026-12-04T19:38:00Z",
        gameTime: null,
      },
      location: { ...stanton, id: "hurston", name: "Hurston" },
      path: ["hurston", "stanton"],
      ...extra,
    });

    beforeEach(() => {
      useMarkers.mockReturnValue({
        data: ref({
          markers: [saved("Loot cave", { note: "two boxes" })],
          shared: [
            saved("Ambush", {
              user: { id: "u1", username: "alpha" },
              fleets: [{ id: "f1", name: "Ninetails", slug: "ninetails" }],
            }),
          ],
          fleets: [],
          friendCount: 0,
        }),
        refetch,
      });
      useLocations.mockReturnValue({
        data: ref({ items: [stanton] }),
        isLoading: ref(false),
      });
    });

    it("marks where they are, with a control to hide them", async () => {
      const wrapper = await mount({ signedIn: true });
      const scene = wrapper.findComponent(StarmapScene);

      expect(marksOf(scene).get("stanton")?.markers).toHaveLength(2);

      (inHeader("[data-test='starmap-markers-toggle']") as HTMLElement).click();
      await nextTick();

      expect(marksOf(scene).size).toBe(0);
    });

    it("gives each a pin in its system, over its place or where it drifts", async () => {
      const place = (id: string, kind: string, x: number) => ({
        ...stanton,
        id,
        name: id,
        slug: id,
        kind,
        parentId: null,
        position: [x, 0, 0],
        radius: 1_000_000,
        shownOnStarmap: true,
        shownWithParentOnly: false,
        alwaysShown: false,
        quantumTravelDestination: true,
        amenities: [],
      });
      useLocationStarmap.mockReturnValue({
        data: ref({
          system: stanton,
          places: [
            place("star", LocationKindEnum.STAR, 0),
            place("hurston", LocationKindEnum.PLANET, 12_000_000_000),
          ],
        }),
        isLoading: ref(false),
        isPlaceholderData: ref(false),
        isError: ref(false),
      });
      const position = { ...saved("").position, body: null };
      useMarkers.mockReturnValue({
        data: ref({
          markers: [
            saved("Loot cave"),
            saved("Wreck", { position, location: stanton, path: ["stanton"] }),
            saved("Elsewhere", { path: ["ruin", "pyro"] }),
          ],
          shared: [saved("Ambush", { user: { id: "u1", username: "alpha" } })],
          fleets: [],
          friendCount: 0,
        }),
        refetch,
      });

      const wrapper = await mount({ signedIn: true, system: "stanton" });
      const scene = wrapper.findComponent(StarmapScene);
      const { items } = scene.props("scene") as { items: StarmapItem[] };
      const hurston = items.find((item) => item.key === "hurston")!;
      const pins = scene.props("pins") as {
        marker: { name: string };
        position: number[];
      }[];

      expect(pins.map((pin) => pin.marker.name)).toEqual([
        "Loot cave",
        "Wreck",
        "Ambush",
      ]);
      expect(pins[0].position).toEqual(hurston.position);
      expect(pins[1].position).not.toEqual(hurston.position);
      expect(pins[2].position).toEqual(hurston.position);
      // The pins show them: the badges don't count them too.
      expect(marksOf(scene).size).toBe(0);
    });

    it("lists them on the card, with who shares one", async () => {
      const wrapper = await mount({ signedIn: true });
      const scene = wrapper.findComponent(StarmapScene);
      const { items } = scene.props("scene") as { items: StarmapItem[] };

      scene.vm.$emit(
        "focus",
        items.find((item) => item.key === "stanton"),
      );
      await nextTick();

      const list = wrapper.findAll("[data-test='starmap-markers'] li");
      expect(list[0].text()).toContain("two boxes");
      expect(list[1].text()).toContain("alpha");
    });

    it("lets the reader choose who sees their own, but not others'", async () => {
      const opened = vi.fn();
      const stop = useComlink().on("open-modal", opened);

      const wrapper = await mount({ signedIn: true });
      const scene = wrapper.findComponent(StarmapScene);
      const { items } = scene.props("scene") as { items: StarmapItem[] };
      scene.vm.$emit(
        "focus",
        items.find((item) => item.key === "stanton"),
      );
      await nextTick();

      const buttons = wrapper.findAll("[data-test='starmap-marker-share']");
      expect(buttons).toHaveLength(1);
      await buttons[0].trigger("click");

      expect(opened.mock.lastCall?.[0].props).toMatchObject({
        marker: { name: "Loot cave" },
        friendCount: 0,
      });
      stop();
    });

    it("lets the reader add one, and edit their own", async () => {
      const opened = vi.fn();
      const stop = useComlink().on("open-modal", opened);

      const wrapper = await mount({ signedIn: true });
      (inHeader("[data-test='starmap-marker-add']") as HTMLElement).click();
      expect(opened.mock.lastCall?.[0].props.marker).toBeUndefined();

      const scene = wrapper.findComponent(StarmapScene);
      const { items } = scene.props("scene") as { items: StarmapItem[] };
      scene.vm.$emit(
        "focus",
        items.find((item) => item.key === "stanton"),
      );
      await nextTick();

      const buttons = wrapper.findAll("[data-test='starmap-marker-edit']");
      expect(buttons).toHaveLength(1);
      await buttons[0].trigger("click");
      expect(opened.mock.lastCall?.[0].props.marker.name).toBe("Loot cave");
      stop();
    });

    it("offers no new one to a guest or on a fleet's map", async () => {
      await mount();
      expect(inHeader("[data-test='starmap-marker-add']")).toBeNull();
      await mount({ signedIn: true, props: { fleetSlug: "ninetails" } });
      expect(inHeader("[data-test='starmap-marker-add']")).toBeNull();
    });

    it("looks again when one changes", async () => {
      await mount({ signedIn: true });

      useSubscription.mock.lastCall?.[0].received({ type: "changed" });

      expect(refetch).toHaveBeenCalled();
    });

    it("shows none to a guest", async () => {
      await mount();
      expect(inHeader("[data-test='starmap-markers-toggle']")).toBeNull();
    });

    it("shows on a fleet's map what is shared with that fleet", async () => {
      const namesOn = async (fleetSlug: string) => {
        const wrapper = await mount({ signedIn: true, props: { fleetSlug } });
        return marksOf(wrapper.findComponent(StarmapScene))
          .get("stanton")
          ?.markers.map((marker) => marker.name);
      };

      expect(await namesOn("ninetails")).toEqual(["Ambush"]);
      expect(await namesOn("other")).toBeUndefined();
    });
  });
});
