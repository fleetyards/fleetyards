import { DOMWrapper, enableAutoUnmount } from "@vue/test-utils";
import { afterEach, describe, expect, it } from "vitest";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import type { VehicleLoadout } from "@/services/fyApi";
import Component from "./index.vue";

const loadout = (id: string, name: string) =>
  ({ id, name }) as unknown as VehicleLoadout;

const sneak = loadout("s1", "Wikelo Sneak Special");
const war = loadout("s2", "Wikelo War Special");
const mine = loadout("l1", "Brawler");

enableAutoUnmount(afterEach);

const mount = (props: Record<string, unknown> = {}) =>
  mountWithDefaults(Component, {
    props: {
      slug: "aegs-gladius",
      shipName: "Gladius",
      choices: { own: [mine], system: [sneak, war] },
      columns: ["aegs-gladius"],
      ...props,
    },
  });

// The menu is teleported out of the component.
const choice = (id: string) =>
  new DOMWrapper(document.body).get(`[data-test='compare-loadout-${id}']`);

describe("CompareLoadoutPicker", () => {
  it("shows the ship as it comes until a loadout is picked", async () => {
    const wrapper = await mount();

    expect(wrapper.get(".compare-loadout__name").text()).toBe("Stock loadout");

    await choice("s2").trigger("click");

    expect(wrapper.emitted("pick")).toEqual([["aegs-gladius:s2"]]);
  });

  it("goes back to the stock parts", async () => {
    const wrapper = await mount({
      loadout: sneak,
      columns: ["aegs-gladius:s1"],
    });

    expect(wrapper.get(".compare-loadout__name").text()).toBe(
      "Wikelo Sneak Special",
    );

    await choice("stock").trigger("click");

    expect(wrapper.emitted("pick")).toEqual([["aegs-gladius"]]);
  });

  it("does not offer a loadout another column shows", async () => {
    await mount({
      columns: ["aegs-gladius", "aegs-gladius:s1"],
    });

    expect(choice("s1").attributes("disabled")).toBeDefined();
  });

  it("adds a column with the first loadout not shown yet", async () => {
    const wrapper = await mount({
      columns: ["aegs-gladius", "aegs-gladius:l1"],
    });

    await choice("add").trigger("click");

    expect(wrapper.emitted("add")).toEqual([["aegs-gladius:s1"]]);
  });

  it("adds none once every loadout has a column", async () => {
    await mount({
      choices: { own: [], system: [sneak] },
      columns: ["aegs-gladius", "aegs-gladius:s1"],
    });

    expect(choice("add").attributes("disabled")).toBeDefined();
  });

  it("stays away from a ship without loadouts", async () => {
    const wrapper = await mount({ choices: { own: [], system: [] } });

    expect(wrapper.find("[data-test='compare-loadout']").exists()).toBe(false);
  });
});
