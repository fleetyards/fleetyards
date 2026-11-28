import { mount, RouterLinkStub } from "@vue/test-utils";
import { createTestingPinia } from "@pinia/testing";
import type { ModelExtended } from "@/services/fyApi";

vi.mock("@/shared/composables/useI18n", () => ({
  useI18n: () => ({
    t: (key: string, options?: { name?: string }) =>
      options?.name ? `${key}:${options.name}` : key,
  }),
}));

vi.mock("@/shared/composables/useMetaInfo", () => ({
  useMetaInfo: () => ({ updateMetaInfo: vi.fn() }),
}));

import ShipViewsPage from "./views.vue";

const model = {
  id: "model-1",
  name: "Carrack",
  slug: "anvl-carrack",
  media: {},
  metrics: { length: 125.6, beam: 71.7, height: 27.5 },
} as unknown as ModelExtended;

describe("ShipViewsPage", () => {
  it("shows every fleetchart view of the ship under its title", () => {
    const wrapper = mount(ShipViewsPage, {
      props: { model },
      shallow: true,
      global: {
        plugins: [createTestingPinia()],
        stubs: { RouterLink: RouterLinkStub },
      },
    });

    expect(wrapper.find("h1").text()).toBe("title.shipViews:Carrack");
    expect(
      wrapper.findComponent({ name: "FleetchartImages" }).props("model"),
    ).toEqual(model);
  });
});
