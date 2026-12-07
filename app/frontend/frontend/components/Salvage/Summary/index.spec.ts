import { describe, expect, it } from "vitest";
import { createRouter, createWebHashHistory } from "vue-router";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import {
  type ModelSalvageShip,
  type ModelSalvageTarget,
  SalvageActionEnum,
} from "@/services/fyApi";
import Component from "./index.vue";

const router = createRouter({
  history: createWebHashHistory(),
  routes: [
    { path: "/", name: "home", component: { template: "<div />" } },
    { path: "/ships/:slug", name: "ship", component: { template: "<div />" } },
    {
      path: "/catalogue/commodities/:slug/",
      name: "commodity",
      component: { template: "<div />" },
    },
    {
      path: "/tools/trade-routes/",
      name: "trade-routes",
      component: { template: "<div />" },
    },
  ],
});

const vulture: ModelSalvageShip = {
  slug: "drak-vulture",
  name: "Vulture",
  disintegrationMaxRadius: 44.55,
  fractureMaxRadius: 40.5,
  materials: [],
};

const target = (
  action: SalvageActionEnum,
  seconds: number | null,
): ModelSalvageTarget =>
  ({ action, seconds }) as unknown as ModelSalvageTarget;

const mount = async (
  salvager: ModelSalvageShip,
  targets: ModelSalvageTarget[],
) => {
  await router.push({ name: "home" });
  await router.isReady();

  return mountWithDefaults<typeof Component>(Component, {
    props: { salvager, targets },
    plugins: [router],
  });
};

const tileText = (
  wrapper: Awaited<ReturnType<typeof mount>>,
  key: string,
) => wrapper.find(`[data-test="salvage-tile-${key}"]`).text();

describe("SalvageSummary", () => {
  it("counts the hulls per action and spans the pass times", async () => {
    const wrapper = await mount(vulture, [
      target(SalvageActionEnum.DISINTEGRATE, 9),
      target(SalvageActionEnum.DISINTEGRATE, 195),
      target(SalvageActionEnum.OUT_OF_REACH, null),
    ]);

    expect(tileText(wrapper, "disintegrate")).toMatch(/2\s*hulls/);
    expect(tileText(wrapper, "out-of-reach")).toMatch(/1\s*hull(?!s)/);
    expect(tileText(wrapper, "pass")).toContain("9 s – 3:15 min");
    expect(
      wrapper.find('[data-test="salvage-summary-ship"]').attributes("href"),
    ).toBe("#/ships/drak-vulture");
  });

  it("says why a fracture field inside the disintegration reach takes nothing", async () => {
    const wrapper = await mount(vulture, [
      target(SalvageActionEnum.DISINTEGRATE, 9),
    ]);

    expect(tileText(wrapper, "fracture")).toContain(
      "inside its disintegration reach",
    );
  });

  it("leaves out the fracture tile for a ship without a fracture field", async () => {
    const wrapper = await mount({ ...vulture, fractureMaxRadius: null }, []);

    expect(wrapper.find('[data-test="salvage-tile-fracture"]').exists()).toBe(
      false,
    );
    expect(wrapper.find('[data-test="salvage-tile-pass"]').exists()).toBe(
      false,
    );
  });
});
