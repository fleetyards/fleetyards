import { describe, expect, it } from "vitest";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import Component from "./index.vue";

describe("FleetAwardMark", () => {
  it("draws a ship glyph for a ship symbol", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: { award: { kind: "qualification", symbol: "valkyrie" } },
    });

    expect(wrapper.find(".duotone-glyph").exists()).toBe(true);
    expect(wrapper.find("i").exists()).toBe(false);
  });

  it("uses the duotone icon of that name for any other symbol", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: { award: { kind: "qualification", symbol: "container-storage" } },
    });

    expect(wrapper.find("i").classes()).toEqual([
      "fa-duotone",
      "fa-container-storage",
    ]);
  });

  it("falls back to the kind's symbol until one is chosen", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: { award: { kind: "rank", symbol: null } },
    });

    expect(wrapper.find("i").classes()).toContain("fa-chevrons-up");
  });

  it("shows an uploaded icon in place of the symbol", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: {
        award: {
          kind: "commendation",
          symbol: "medal",
          icon: {
            name: "wings.png",
            contentType: "image/png",
            size: 1,
            url: "https://example.test/wings.png",
            smallUrl: "https://example.test/wings-small.png",
          },
        },
      },
    });

    expect(wrapper.find("img").attributes("src")).toBe(
      "https://example.test/wings-small.png",
    );
    expect(wrapper.find("i").exists()).toBe(false);
  });
});
