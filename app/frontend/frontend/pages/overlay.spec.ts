import { afterEach, describe, expect, it, vi } from "vitest";
import { createMemoryHistory, createRouter } from "vue-router";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { routes } from "./routes";
import OverlayPage from "./overlay.vue";

const LATEST =
  "https://github.com/fleetyards/fy-overlay/releases/latest/download";
const WINDOWS =
  "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/143.0.0.0 Safari/537.36";
const LINUX =
  "Mozilla/5.0 (X11; Linux x86_64; rv:146.0) Gecko/20100101 Firefox/146.0";

const mountOn = (userAgent: string) => {
  vi.spyOn(navigator, "userAgent", "get").mockReturnValue(userAgent);
  return mountWithDefaults(OverlayPage);
};

describe("OverlayPage", () => {
  afterEach(() => {
    vi.restoreAllMocks();
  });

  it("offers the installer on Windows, and Linux next to it", async () => {
    const wrapper = await mountOn(WINDOWS);
    const button = wrapper.get("[data-test='overlay-download']");
    const others = wrapper.findAll("[data-test^='overlay-download-']");

    expect(button.attributes("href")).toBe(
      `${LATEST}/Fleetyards-Overlay-Setup.exe`,
    );
    expect(button.text()).toBe("Download for Windows");
    expect(others.map((link) => link.attributes("href"))).toEqual([
      `${LATEST}/Fleetyards-Overlay.AppImage`,
      `${LATEST}/Fleetyards-Overlay.deb`,
      `${LATEST}/Fleetyards-Overlay.rpm`,
    ]);
    expect(wrapper.text()).toContain("Windows warning");
    expect(wrapper.text()).not.toContain("chmod");
  });

  it("offers the AppImage on Linux, and the rest next to it", async () => {
    const wrapper = await mountOn(LINUX);
    const button = wrapper.get("[data-test='overlay-download']");
    const others = wrapper.findAll("[data-test^='overlay-download-']");

    expect(button.attributes("href")).toBe(
      `${LATEST}/Fleetyards-Overlay.AppImage`,
    );
    expect(button.text()).toBe("Download for Linux");
    expect(others.map((link) => link.attributes("href"))).toEqual([
      `${LATEST}/Fleetyards-Overlay-Setup.exe`,
      `${LATEST}/Fleetyards-Overlay.deb`,
      `${LATEST}/Fleetyards-Overlay.rpm`,
    ]);
    expect(wrapper.text()).toContain("chmod +x Fleetyards-Overlay.AppImage");
    expect(wrapper.text()).not.toContain("Windows warning");
  });

  it("links to the source, the bug reports and the releases", async () => {
    const wrapper = await mountWithDefaults(OverlayPage);
    const href = (name: string) =>
      wrapper.get(`[data-test='overlay-${name}']`).attributes("href");

    expect(href("source")).toBe("https://github.com/fleetyards/fy-overlay");
    expect(href("issues")).toMatch(/\/issues$/);
    expect(href("releases")).toMatch(/\/releases$/);
  });

  it.each([
    ["Windows", WINDOWS],
    ["Linux", LINUX],
  ])("has a text for everything it lists on %s", async (_, userAgent) => {
    const wrapper = await mountOn(userAgent);

    expect(wrapper.findAll("dt")).toHaveLength(6);
    expect(wrapper.text()).toContain("server.game.telemetry.enabled 1");
    expect(wrapper.text()).not.toMatch(
      /missing|overlay\.(download|features|notes|otherDownloads)/,
    );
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
      "overlay-feature-dashboard",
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
