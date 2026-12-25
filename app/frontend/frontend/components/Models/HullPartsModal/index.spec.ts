import { describe, expect, it } from "vitest";
import type { ModelHullPart } from "@/services/fyApi";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import Component from "./index.vue";

const part = (name: string, detachRatio?: number): ModelHullPart => ({
  name,
  health: 100,
  category: "breakable",
  detachRatio,
});

const mountParts = (hullParts: ModelHullPart[]) =>
  mountWithDefaults(Component, { props: { hullHealth: 100, hullParts } });

describe("ModelHullPartsModal", () => {
  it("marks only the parts with a break-off point they can reach", async () => {
    const wrapper = await mountParts([
      part("Wing_Left", 1),
      part("Tail", 0),
      part("Nose", 1600),
      part("Body"),
    ]);

    const marked = wrapper
      .findAll(".parts-table tr")
      .filter((row) => row.find("[data-test='hull-part-breaks-off']").exists());

    expect(marked).toHaveLength(1);
    expect(marked[0].text()).toContain("Wing Left");
  });

  it("explains the mark only where one is shown", async () => {
    const notes = async (parts: ModelHullPart[]) =>
      (await mountParts(parts)).findAll(".parts-note").length;

    expect(await notes([part("Wing", 1)])).toBe(2);
    expect(await notes([part("Wing", 0)])).toBe(1);
  });
});
