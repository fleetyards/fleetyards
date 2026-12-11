import { describe, expect, it } from "vitest";
import {
  createMemoryHistory,
  createRouter,
  type LocationQuery,
} from "vue-router";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import Component from "./index.vue";

const mount = async (query: LocationQuery) => {
  const router = createRouter({
    history: createMemoryHistory(),
    routes: [
      {
        path: "/tools/mining/",
        component: { template: "<div />" },
        meta: { title: "tools.miningReach" },
      },
    ],
  });
  await router.push("/tools/mining/?utm_source=x");

  return mountWithDefaults(Component, {
    props: { query },
    plugins: [router],
  });
};

describe("ToolsShareBtn", () => {
  it("shares the tool's address with what it is set to", async () => {
    const wrapper = await mount({ resistance: "40" });

    expect(wrapper.findComponent({ name: "ShareBtn" }).props("url")).toBe(
      `${window.location.origin}/tools/mining/?resistance=40`,
    );
  });

  it("offers nothing while nothing is set", async () => {
    const wrapper = await mount({
      resistance: undefined,
    } as unknown as LocationQuery);

    expect(wrapper.find('[data-test="tool-share"]').exists()).toBe(false);
  });
});
