import { mount } from "@vue/test-utils";
import { createTestingPinia } from "@pinia/testing";
import type { ModelExtended } from "@/services/fyApi";

vi.mock("@/shared/composables/useI18n", () => ({
  useI18n: () => ({
    t: (key: string) => (key === "number.units.uec" ? "aUEC" : key),
    toDollar: (value: number) => `$${value}`,
    toUEC: (value: number) => `${value} aUEC`,
    currentLocale: () => "en",
  }),
}));

import Actions from "./index.vue";

const model = {
  id: "model-1",
  name: "Galaxy",
  slug: "galaxy",
  rsiName: "Galaxy",
  onSale: true,
  pledgePrice: 400,
  links: { storeUrl: "https://example.test/galaxy" },
  media: {},
  availability: { soldAt: [], rentalAt: [] },
} as unknown as ModelExtended;

const mountActions = (extra: Partial<ModelExtended> = {}) =>
  mount(Actions, {
    props: { model: { ...model, ...extra } as ModelExtended },
    shallow: true,
    global: {
      plugins: [createTestingPinia()],
      directives: { Tooltip: {} },
      renderStubDefaultSlot: true,
    },
  });

describe("ShipDetailActions", () => {
  it("shows the in-game price in short on the availability button", () => {
    const wrapper = mountActions({
      price: 9_634_500,
    } as Partial<ModelExtended>);

    expect(wrapper.find("[data-test='ship-detail-price-in-game']").text()).toBe(
      "9.6M aUEC",
    );
  });

  it("leaves the price off a ship the game does not sell", () => {
    const wrapper = mountActions({ price: undefined });

    expect(
      wrapper.find("[data-test='ship-detail-price-in-game']").exists(),
    ).toBe(false);
    expect(
      wrapper.find("[data-test='ship-detail-availability']").exists(),
    ).toBe(true);
  });

  it("only links a sale where there is a store page", () => {
    const wrapper = mountActions({ links: {} } as Partial<ModelExtended>);

    expect(
      wrapper.find("[data-test='ship-detail-price']").text(),
    ).not.toContain("actions.model.onSale");
  });
});
