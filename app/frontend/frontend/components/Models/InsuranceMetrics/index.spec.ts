import { describe, expect, it } from "vitest";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import Component from "./index.vue";

describe("ModelInsuranceMetrics", () => {
  it("shows the claim times as minutes and seconds, and the fee", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: {
        insurance: {
          claimMinutes: 5.83,
          expeditedClaimMinutes: 1.94,
          expediteFee: 2335,
        },
      },
    });

    const text = wrapper.get("[data-test='insurance-metrics']").text();
    expect(text).toContain("5:50");
    expect(text).toContain("1:56");
    expect(text).toContain("2\u202f335");
  });

  it("leaves out a figure the ship has none of", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: {
        insurance: {
          claimMinutes: 5,
          expeditedClaimMinutes: 0,
          expediteFee: 0,
        },
      },
    });

    expect(wrapper.findAll(".metrics-card__tile")).toHaveLength(1);
  });

  it("does not render without insurance data", async () => {
    const wrapper = await mountWithDefaults(Component, { props: {} });

    expect(wrapper.find("[data-test='insurance-metrics']").exists()).toBe(
      false,
    );
  });
});
