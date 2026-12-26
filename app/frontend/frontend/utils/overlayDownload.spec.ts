import { describe, expect, it } from "vitest";
import { overlaySystem } from "./overlayDownload";

describe("overlaySystem", () => {
  it.each([
    ["Windows", "Mozilla/5.0 (Windows NT 10.0; Win64; x64)", "windows"],
    ["Linux", "Mozilla/5.0 (X11; Linux x86_64)", "linux"],
    ["Ubuntu's Firefox", "Mozilla/5.0 (X11; Ubuntu; Linux x86_64)", "linux"],
    ["Android", "Mozilla/5.0 (Linux; Android 10; K)", "windows"],
    ["macOS", "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)", "windows"],
    ["ChromeOS", "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0)", "windows"],
  ])("offers %s the right download", (_, userAgent, system) => {
    expect(overlaySystem(userAgent)).toBe(system);
  });
});
