import { describe, expect, it } from "vitest";
import type { Hardpoint } from "@/services/fyApi";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import Component from "./index.vue";

const relay = (slots: number) =>
  ({
    category: "relay",
    component: { typeData: { fuses: { slots } } },
  }) as unknown as Hardpoint;

describe("ModelHullMetrics", () => {
  it("shows what a penetrating shot does inside, and the fuse slots", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: {
        hullHealth: 6500,
        penetrationMultipliers: { fuse: 0, component: 0.4 },
        hardpoints: [relay(3), relay(2)],
      },
    });

    expect(wrapper.get("[data-test='hull-component-damage'] dd").text()).toBe(
      "40%",
    );
    expect(wrapper.get("[data-test='hull-fuse-damage'] dd").text()).toBe("0%");

    const slots = wrapper.get("[data-test='hull-fuse-slots'] dd").text();
    expect(slots).toContain("5");
    expect(slots).toContain("2");
  });

  it("leaves the rows out for a ship without those facts", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: { hullHealth: 6500 },
    });

    expect(wrapper.find(".metrics-card__row").exists()).toBe(false);
  });
});
