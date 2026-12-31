import { describe, expect, it } from "vitest";
import { createRouter, createWebHashHistory } from "vue-router";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import type { StarmapMark } from "@/frontend/components/Starmap/hangar";
import { LocationKindEnum, type LocationTreeNode } from "@/services/fyApi";
import Component from "./index.vue";

const marks = await vi.hoisted(async () => {
  const { ref } = await import("vue");
  return ref(new Map<string, StarmapMark>());
});

vi.mock("@/frontend/composables/usePlaceMarks", () => ({
  usePlaceMarks: () => ({ marks }),
}));

const router = async () => {
  const instance = createRouter({
    history: createWebHashHistory(),
    routes: [
      {
        path: "/locations/:slug",
        name: "location",
        component: { template: "<div />" },
      },
    ],
  });

  await instance.push({ name: "location", params: { slug: "levski" } });
  await instance.isReady();

  return instance;
};

const node = (
  id: string,
  name: string,
  kind: LocationKindEnum,
  children: LocationTreeNode[] = [],
  extra: Partial<LocationTreeNode> = {},
): LocationTreeNode => ({
  location: {
    id,
    name,
    slug: id,
    kind,
    parentName: null,
    shownOnStarmap: true,
    color: null,
  },
  counts: [],
  lagrangePoints: [],
  gateways: [],
  children,
  ...extra,
});

const nyx = node("nyx-system", "Nyx System", LocationKindEnum.SYSTEM, [
  node(
    "nyx",
    "Nyx",
    LocationKindEnum.STAR,
    [
      node("nyx-1", "Nyx I", LocationKindEnum.PLANET),
      node("delamar", "Delamar", LocationKindEnum.MOON, [
        node("levski", "Levski", LocationKindEnum.CITY),
      ]),
    ],
    {
      gateways: [
        {
          id: "pyro-gateway",
          name: "Pyro Gateway",
          slug: "pyro-gateway",
          kind: LocationKindEnum.STATION,
          parentName: "Nyx",
        },
      ],
    },
  ),
]);

const mount = async (props: Record<string, unknown>) =>
  mountWithDefaults(Component, {
    props: { tree: nyx, ...props },
    plugins: [await router()],
  });

describe("LocationSystemStrip", () => {
  beforeEach(() => {
    marks.value = new Map();
  });

  it("marks the star and each body with the reader's ships and people", async () => {
    const mark = (ships: number, people: number): StarmapMark => ({
      ships: Array.from({ length: ships }, (_, index) => ({
        vehicleId: `v${index}`,
        name: null,
        modelName: "Cutlass Black",
        modelSlug: "cutlass-black",
        angledView: null,
        locationSyncedAt: null,
        location: nyx.location,
        path: [],
      })),
      people: Array.from({ length: people }, (_, index) => ({
        id: `u${index}`,
        username: `user${index}`,
        currentLocation: nyx.location,
        path: [],
        friend: true,
        fleets: [],
      })),
      markers: [],
      lastSeen: false,
    });
    marks.value = new Map([
      ["nyx-system", mark(2, 1)],
      ["delamar", mark(0, 1)],
    ]);

    const wrapper = await mount({});

    const badges = wrapper.findAll("[data-test='location-presence-badge']");
    expect(badges).toHaveLength(2);
    expect(wrapper.get(".location-strip__star").text()).toContain("2");
    expect(
      wrapper
        .findAll(".location-strip__body")[1]
        .find("[data-test='location-presence-badge']")
        .exists(),
    ).toBe(true);
    expect(
      wrapper
        .findAll(".location-strip__body")[0]
        .find("[data-test='location-presence-badge']")
        .exists(),
    ).toBe(false);
  });

  it("lays the bodies out from the star in orbit order", async () => {
    const wrapper = await mount({});

    const names = wrapper
      .findAll(".location-strip__body .location-strip__name")
      .map((name) => name.text());

    expect(names).toEqual(["Nyx I", "Delamar"]);
    expect(wrapper.text()).toContain("Pyro Gateway");
  });

  it("lights the path, lists the lit body's moons and cities and keeps the jump points when compact", async () => {
    const wrapper = await mount({
      compact: true,
      path: ["nyx-system", "nyx", "delamar", "levski"],
    });

    expect(wrapper.find(".location-strip__body--lit").text()).toContain(
      "Delamar",
    );
    expect(wrapper.find(".location-strip__moon--lit").text()).toBe("Levski");
    expect(wrapper.text()).toContain("Pyro Gateway");
  });

  it("lights the gateway whose page is open", async () => {
    const wrapper = await mount({ path: ["nyx-system", "pyro-gateway"] });

    const gateway = wrapper.get(".location-strip__gateway");

    expect(gateway.classes()).toContain("location-strip__gateway--lit");
    expect(gateway.attributes("aria-current")).toBe("page");
  });

  // A clinic inside the gateway lights the gateway, but the page is the
  // clinic's.
  it("lights a gateway a place sits in without calling it the page", async () => {
    const wrapper = await mount({
      path: ["nyx-system", "pyro-gateway", "pyro-gateway-clinic"],
    });

    const gateway = wrapper.get(".location-strip__gateway");

    expect(gateway.classes()).toContain("location-strip__gateway--lit");
    expect(gateway.attributes("aria-current")).toBeUndefined();
  });

  it("labels an unstable star, in the compact strip too", async () => {
    const pyro = node("pyro-system", "Pyro System", LocationKindEnum.SYSTEM, [
      node("pyro", "Pyro", LocationKindEnum.STAR),
    ]);
    pyro.children[0].location.unstable = true;

    const wrapper = await mountWithDefaults(Component, {
      props: { tree: pyro, compact: true },
      plugins: [await router()],
    });

    expect(wrapper.get("[data-test='star-unstable']").text()).toBe("Unstable");
  });
});
