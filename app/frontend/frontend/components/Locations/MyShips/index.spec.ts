import { describe, expect, it } from "vitest";
import { createRouter, createWebHashHistory } from "vue-router";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import {
  LocationKindEnum,
  type HangarStarmapShip,
  type LocationLink,
} from "@/services/fyApi";
import Component from "./index.vue";

const router = async () => {
  const instance = createRouter({
    history: createWebHashHistory(),
    routes: [
      { path: "/", name: "home", component: { template: "<div />" } },
      {
        path: "/locations/:slug",
        name: "location",
        component: { template: "<div />" },
      },
      {
        path: "/hangar/:username/:segment",
        name: "hangar-vehicle",
        component: { template: "<div />" },
      },
    ],
  });

  await instance.push({ name: "home" });
  await instance.isReady();

  return instance;
};

const hurston: LocationLink = {
  id: "hurston",
  slug: "hurston",
  name: "Hurston",
  kind: LocationKindEnum.PLANET,
  parentName: "Stanton",
};

const lorville: LocationLink = {
  id: "lorville",
  slug: "lorville",
  name: "Lorville",
  kind: LocationKindEnum.CITY,
  parentName: "Hurston",
};

const ship = (
  vehicleId: string,
  overrides: Partial<HangarStarmapShip> = {},
): HangarStarmapShip => ({
  vehicleId,
  name: null,
  modelName: "Cutlass Black",
  modelSlug: "cutlass-black",
  angledView: null,
  locationSyncedAt: null,
  location: hurston,
  path: ["hurston", "stanton"],
  ...overrides,
});

const mount = async (
  props: Partial<InstanceType<typeof Component>["$props"]> = {},
) =>
  mountWithDefaults(Component, {
    props: {
      ships: [ship("a")],
      lastSeen: null,
      locationId: "hurston",
      ...props,
    },
    initialState: {
      session: { currentUser: { id: "user-1", username: "torlek" } },
    },
    plugins: [await router()],
  });

describe("LocationMyShips", () => {
  it("links each ship to its hangar page and names a place inside this one", async () => {
    const wrapper = await mount({
      ships: [
        ship("a", { name: "Jolly Roger" }),
        ship("b", { location: lorville, path: ["lorville", "hurston"] }),
      ],
    });

    const rows = wrapper.findAll('[data-test="location-my-ship"]');
    expect(rows).toHaveLength(2);
    expect(rows[0].find("a").attributes("href")).toBe(
      "#/hangar/torlek/a-jolly-roger",
    );
    expect(rows[0].text()).toContain("Cutlass Black");
    expect(rows[0].text()).not.toContain("Lorville");
    expect(rows[1].text()).toContain("Lorville");
  });

  it("shows each ship by its angled view, with an icon for a model without one", async () => {
    const wrapper = await mount({
      ships: [
        ship("a", {
          angledView: {
            name: "angled.png",
            contentType: "image/png",
            size: 1,
            url: "/angled.png",
            smallUrl: "/angled-small.png",
          },
        }),
        ship("b"),
      ],
    });

    const rows = wrapper.findAll('[data-test="location-my-ship"]');
    expect(
      rows[0].find('[data-test="location-my-ship-view"]').attributes("src"),
    ).toBe("/angled-small.png");
    expect(rows[1].find('[data-test="location-my-ship-view"]').exists()).toBe(
      false,
    );
    expect(rows[1].find(".fa-rocket").exists()).toBe(true);
  });

  it("marks the ships the game sync placed", async () => {
    const wrapper = await mount({
      ships: [ship("a", { locationSyncedAt: "2026-12-04T19:38:00Z" })],
    });

    expect(wrapper.find('[data-test="location-my-ship-synced"]').exists()).toBe(
      true,
    );
  });

  it("says where the last flight ended", async () => {
    const wrapper = await mount({
      ships: [],
      lastSeen: {
        location: lorville,
        path: ["lorville", "hurston"],
        at: "2026-12-04T19:38:00Z",
      },
    });

    const row = wrapper.find('[data-test="location-my-last-flight"]');
    expect(row.text()).toContain("Your last flight ended here");
    expect(row.text()).toContain("Lorville");
  });

  it("folds a long list away", async () => {
    const wrapper = await mount({
      ships: Array.from({ length: 7 }, (_, index) => ship(`v${index}`)),
    });

    expect(wrapper.findAll('[data-test="location-my-ship"]')).toHaveLength(5);

    await wrapper.find('[data-test="location-my-ships-more"]').trigger("click");

    expect(wrapper.findAll('[data-test="location-my-ship"]')).toHaveLength(7);
  });
});
