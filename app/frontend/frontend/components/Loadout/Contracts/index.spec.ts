import { describe, expect, it } from "vitest";
import { createRouter, createWebHashHistory } from "vue-router";
import type { VehicleLoadout } from "@/services/fyApi";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import Component from "./index.vue";

const page = { template: "<div />" };

const router = createRouter({
  history: createWebHashHistory(),
  routes: [
    { path: "/", name: "home", component: page },
    { path: "/missions/:slug", name: "mission", component: page },
  ],
});

const mount = (contracts?: { slug: string; name: string }[]) =>
  mountWithDefaults(Component, {
    props: {
      loadout: { id: "s1", contracts } as unknown as VehicleLoadout,
    },
    plugins: [router],
  });

describe("LoadoutContracts", () => {
  it("links the contracts that reward the loadout", async () => {
    const wrapper = await mount([
      { slug: "super-idris", name: "Special Idris For Killing" },
    ]);

    expect(wrapper.text()).toContain("Special Idris For Killing");
    expect(wrapper.get("a").attributes("href")).toContain(
      "/missions/super-idris",
    );
  });

  it("says nothing about a loadout no contract rewards", async () => {
    for (const contracts of [[], undefined]) {
      const wrapper = await mount(contracts);

      expect(wrapper.find("[data-test='loadout-contracts']").exists()).toBe(
        false,
      );
    }
  });
});
