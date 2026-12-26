import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { describe, expect, it } from "vitest";
import { createRouter, createWebHashHistory } from "vue-router";
import type { ListedLoadout } from "@/services/fyApi";
import Component from "./index.vue";

const mountRow = async (publicHangar: boolean, burstDps: number | null) => {
  const page = { template: "<div />" };
  const router = createRouter({
    history: createWebHashHistory(),
    routes: [
      { path: "/loadouts", name: "loadouts", component: page },
      { path: "/ships/:slug", name: "ship", component: page },
      { path: "/hangar/:username", name: "hangar-public", component: page },
    ],
  });
  await router.push({ path: "/loadouts", query: { page: "3" } });

  return mountWithDefaults(Component, {
    props: {
      loadout: {
        id: "p1",
        name: "Bounty fit",
        burstDps,
        model: { id: "m1", name: "Gladius", slug: "aegs-gladius" },
        owner: { username: "ada", publicHangar },
      } as unknown as ListedLoadout,
    },
    plugins: [router],
  });
};

describe("ListedLoadoutRow", () => {
  it("opens the loadout on its ship and narrows the list to that ship", async () => {
    const wrapper = await mountRow(true, 1234);

    expect(wrapper.get("a").attributes("href")).toContain(
      "/ships/aegs-gladius?loadout=p1",
    );
    const ship = wrapper.get("[data-test='listed-loadout-ship']");
    expect(ship.attributes("href")).toContain("?modelSlugEq=aegs-gladius");
    expect(wrapper.text()).toContain("Burst DPS");
  });

  it("names the owner, with a link only to a hangar that opens", async () => {
    const open = await mountRow(true, null);
    const closed = await mountRow(false, null);

    const owner = "[data-test='loadout-owner']";
    expect(open.get(`${owner} a`).attributes("href")).toContain("/hangar/ada");
    expect(closed.get(owner).text()).toContain("ada");
    expect(closed.find(`${owner} a`).exists()).toBe(false);
    expect(closed.text()).not.toContain("Burst DPS");
  });
});
