import { describe, expect, it } from "vitest";
import { createMemoryHistory, createRouter } from "vue-router";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { routes } from "./routes";
import OverlayPage from "./overlay.vue";

describe("OverlayPage", () => {
  it("links to the newest installer under its fixed name", async () => {
    const wrapper = await mountWithDefaults(OverlayPage);

    expect(
      wrapper.get("[data-test='overlay-download']").attributes("href"),
    ).toBe(
      "https://github.com/fleetyards/fy-overlay/releases/latest/download/Fleetyards-Overlay-Setup.exe",
    );
  });

  it("links to the source, the bug reports and the releases", async () => {
    const wrapper = await mountWithDefaults(OverlayPage);
    const href = (name: string) =>
      wrapper.get(`[data-test='overlay-${name}']`).attributes("href");

    expect(href("source")).toBe("https://github.com/fleetyards/fy-overlay");
    expect(href("issues")).toMatch(/\/issues$/);
    expect(href("releases")).toMatch(/\/releases$/);
  });

  it("has a text for everything it lists", async () => {
    const wrapper = await mountWithDefaults(OverlayPage);

    expect(wrapper.findAll("dt")).toHaveLength(6);
    expect(wrapper.text()).toContain("server.game.telemetry.enabled 1");
    expect(wrapper.text()).not.toMatch(/missing|overlay\.(features|notes)/);
  });

  it("leads with sync and squads, and leaves the search for last", async () => {
    const wrapper = await mountWithDefaults(OverlayPage);

    expect(
      wrapper
        .findAll("[data-test^='overlay-feature-']")
        .map((feature) => feature.attributes("data-test")),
    ).toEqual([
      "overlay-feature-sync",
      "overlay-feature-squads",
      "overlay-feature-vitals",
      "overlay-feature-search",
    ]);
  });

  it("is open to everybody at /overlay/", () => {
    const router = createRouter({ history: createMemoryHistory(), routes });
    const route = router.resolve("/overlay/");

    expect(route.name).toBe("overlay");
    expect(route.meta.needsAuthentication).toBeUndefined();
  });
});
