import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { describe, expect, it } from "vitest";
import Component from "./index.vue";
import BaseSelect from "@/shared/components/base/Select/index.vue";
import type {
  LoadoutPickerFacet,
  LoadoutPickerOption,
  LoadoutPickerSort,
} from "./types";

const MANUFACTURERS = ["Behring", "Klaus & Werner", "Hurston Dynamics"];

// A weapon slot's worth of options: 90, three makers, a few owned or stock.
const MANY: LoadoutPickerOption[] = Array.from({ length: 90 }, (_, index) => ({
  id: `gun-${index}`,
  name: `Gun ${String(index).padStart(2, "0")}`,
  manufacturer: MANUFACTURERS[index % 3],
  owned: index % 30 === 0,
  stock: index === 7,
  sortValues: { dps: (index * 37) % 101 },
}));

const SORTS: LoadoutPickerSort[] = [{ key: "dps", label: "DPS" }];

type Props = {
  title?: string;
  options?: LoadoutPickerOption[];
  selectedId?: string;
  sorts?: LoadoutPickerSort[];
  clearable?: boolean;
  facets?: LoadoutPickerFacet[];
  sheet?: boolean;
};

const mount = (props: Props = {}, attachTo?: Element) =>
  mountWithDefaults(Component, {
    props: { title: "Left wing", options: MANY, ...props },
    attachTo,
  });

type Wrapper = Awaited<ReturnType<typeof mount>>;

const names = (wrapper: Wrapper) =>
  wrapper
    .findAll("[data-test='loadout-picker-option'] .loadout-picker__name")
    .map((name) => name.text());

const selectFor = (wrapper: Wrapper, name: string) =>
  wrapper
    .findAllComponents(BaseSelect)
    .find((select) => (select.props() as { name?: string }).name === name);

const sortChip = (wrapper: Wrapper, label: string) =>
  wrapper
    .findAll("[data-test='loadout-picker-sort'] .base-list-toolbar-chip")
    .find((chip) => chip.text() === label);

describe("LoadoutPicker", () => {
  it("shows an option it cannot pick, says why, and does not pick it", async () => {
    const wrapper = await mount({
      options: [
        { id: "cargo", name: "Cargo Module" },
        { id: "refinery", name: "Refinery Module", unavailable: "In Concept" },
      ],
    });

    const [cargo, refinery] = wrapper.findAll(
      "[data-test='loadout-picker-option']",
    );
    expect(refinery.attributes("aria-disabled")).toBe("true");
    expect(
      refinery.find("[data-test='loadout-picker-unavailable']").text(),
    ).toBe("In Concept");

    await refinery.trigger("click");
    await refinery.trigger("mouseenter");
    expect(wrapper.emitted("pick")).toBeUndefined();
    expect(wrapper.emitted("preview")).toBeUndefined();

    await cargo.trigger("click");
    expect(wrapper.emitted("pick")).toEqual([["cargo"]]);
  });

  it("lists every option, by name, with the total", async () => {
    const wrapper = await mount();

    expect(names(wrapper)).toHaveLength(90);
    expect(names(wrapper)[0]).toBe("Gun 00");
    expect(wrapper.get("[data-test='loadout-picker-count']").text()).toContain(
      "90 options",
    );
  });

  it("narrows the list to what the search matches, by name or maker", async () => {
    const wrapper = await mount();

    await wrapper
      .get("[data-test='loadout-picker-search'] input")
      .setValue("gun 4");
    expect(names(wrapper)).toEqual(
      Array.from({ length: 10 }, (_, i) => `Gun 4${i}`),
    );
    expect(wrapper.get("[data-test='loadout-picker-count']").text()).toContain(
      "10 of 90",
    );

    await wrapper
      .get("[data-test='loadout-picker-search'] input")
      .setValue("klaus");
    expect(names(wrapper)).toHaveLength(30);
  });

  it("says so when nothing matches, and resets every filter in one go", async () => {
    const wrapper = await mount();

    await wrapper
      .get("[data-test='loadout-picker-search'] input")
      .setValue("no such gun");
    expect(
      wrapper.find("[data-test='loadout-picker-no-matches']").exists(),
    ).toBe(true);

    await wrapper.get("[data-test='loadout-picker-reset']").trigger("click");
    expect(names(wrapper)).toHaveLength(90);
  });

  it("counts the owned and stock options on their filters", async () => {
    const wrapper = await mount();

    expect(wrapper.get("[data-test='loadout-picker-owned']").text()).toContain(
      "3",
    );
    expect(wrapper.get("[data-test='loadout-picker-stock']").text()).toContain(
      "1",
    );
  });

  it("keeps owned and stock options together when both are asked for", async () => {
    const wrapper = await mount();

    await wrapper
      .get("[data-test='loadout-picker-owned'] button")
      .trigger("click");
    expect(names(wrapper)).toEqual(["Gun 00", "Gun 30", "Gun 60"]);

    await wrapper
      .get("[data-test='loadout-picker-stock'] button")
      .trigger("click");
    expect(names(wrapper)).toEqual(["Gun 00", "Gun 30", "Gun 60", "Gun 07"]);
  });

  it("offers ownership filters only where an option has that ownership", async () => {
    const wrapper = await mount({
      options: MANY.map(
        ({ owned: _owned, stock: _stock, ...option }) => option,
      ),
    });

    expect(wrapper.find("[data-test='loadout-picker-owned']").exists()).toBe(
      false,
    );
    expect(wrapper.find("[data-test='loadout-picker-stock']").exists()).toBe(
      false,
    );
  });

  it("filters by a facet behind the filter button, leaving out one that narrows nothing", async () => {
    const wrapper = await mount({
      options: [
        {
          id: "a",
          name: "Repeater",
          facets: { type: "Laser Repeater", grade: "A" },
        },
        {
          id: "b",
          name: "Cannon",
          facets: { type: "Laser Cannon", grade: "A" },
        },
      ],
      facets: [
        { key: "type", label: "Type" },
        { key: "grade", label: "Grade" },
      ],
    });

    await wrapper
      .get("[data-test='loadout-picker-filters-toggle']")
      .trigger("click");

    expect(
      wrapper.find("[data-test='loadout-picker-facet-grade']").exists(),
    ).toBe(false);

    await wrapper
      .findAllComponents({ name: "BaseChip" })
      .find((chip) => chip.text().includes("Laser Cannon"))!
      .vm.$emit("toggle");
    await nextTick();

    expect(names(wrapper)).toEqual(["Cannon"]);
    expect(
      wrapper.get("[data-test='loadout-picker-filters-count']").text(),
    ).toBe("1");
  });

  it("filters by maker, offered only where there is more than one", async () => {
    const wrapper = await mount();
    await wrapper
      .get("[data-test='loadout-picker-filters-toggle']")
      .trigger("click");

    selectFor(wrapper, "loadout-picker-manufacturer")?.vm.$emit(
      "update:modelValue",
      "Behring",
    );
    await nextTick();
    expect(names(wrapper)).toHaveLength(30);

    const single = await mount({
      options: MANY.slice(0, 3).map((option) => ({
        ...option,
        manufacturer: "Behring",
      })),
    });
    expect(selectFor(single, "loadout-picker-manufacturer")).toBeUndefined();
  });

  it("sorts by the caller's figure, highest first, and keeps unscored ones last", async () => {
    const options = [
      { id: "a", name: "Alpha", sortValues: { dps: 10 } },
      { id: "b", name: "Bravo" },
      { id: "c", name: "Charlie", sortValues: { dps: 30 } },
    ];
    const wrapper = await mount({ options, sorts: SORTS });

    expect(names(wrapper)).toEqual(["Charlie", "Alpha", "Bravo"]);

    // The default's own field flips to the other direction first.
    await sortChip(wrapper, "DPS")?.trigger("click");
    expect(names(wrapper)).toEqual(["Alpha", "Charlie", "Bravo"]);

    await sortChip(wrapper, "Name")?.trigger("click");
    expect(names(wrapper)).toEqual(["Alpha", "Bravo", "Charlie"]);

    await sortChip(wrapper, "Name")?.trigger("click");
    expect(names(wrapper)).toEqual(["Charlie", "Bravo", "Alpha"]);
  });

  it("keeps owned options ahead whichever way the list is sorted", async () => {
    const options: LoadoutPickerOption[] = [
      { id: "a", name: "Alpha", sortValues: { dps: 30 } },
      {
        id: "b",
        name: "Bravo",
        owned: true,
        ownedCount: 3,
        places: [
          { name: "Workshop", count: 2 },
          { name: "Old Faithful", count: 1 },
        ],
        crafted: "Crafted 750",
        sortValues: { dps: 10 },
      },
      { id: "c", name: "Charlie", sortValues: { dps: 20 } },
    ];
    const wrapper = await mount({ options, sorts: SORTS });

    expect(names(wrapper)).toEqual(["Bravo", "Alpha", "Charlie"]);
    await sortChip(wrapper, "Name")?.trigger("click");
    expect(names(wrapper)[0]).toBe("Bravo");

    const owned = wrapper.findAll("[data-test='loadout-picker-option']")[0];
    expect(owned.get("[data-test='loadout-picker-places']").text()).toBe(
      "Workshop × 2 · Old Faithful × 1",
    );
    expect(owned.get("[data-test='loadout-picker-crafted']").text()).toBe(
      "Crafted 750",
    );
    expect(owned.attributes("aria-label")).toContain("Owned × 3");
  });

  it("sorts by name alone where the caller has no figure to sort by", async () => {
    const wrapper = await mount();

    expect(
      wrapper
        .findAll("[data-test='loadout-picker-sort'] .base-list-toolbar-chip")
        .map((chip) => chip.text()),
    ).toEqual(["Name"]);

    await sortChip(wrapper, "Name")?.trigger("click");
    // The three owned ones lead.
    expect(names(wrapper).slice(0, 4)).toEqual([
      "Gun 60",
      "Gun 30",
      "Gun 00",
      "Gun 89",
    ]);
  });

  it("marks what the socket holds and picks another", async () => {
    const wrapper = await mount({ selectedId: "gun-4" });

    const selected = wrapper.findAll(".loadout-picker__option--selected");
    expect(selected).toHaveLength(1);
    expect(selected[0].text()).toContain("Gun 04");

    await wrapper
      .findAll("[data-test='loadout-picker-option']")[5]
      .trigger("click");
    expect(wrapper.emitted("pick")).toEqual([["gun-3"]]);
  });

  it("empties the socket from its own choice, unless the caller forbids it", async () => {
    const wrapper = await mount({ selectedId: "gun-3" });

    await wrapper.get("[data-test='loadout-picker-empty']").trigger("click");
    expect(wrapper.emitted("pick")).toEqual([[null]]);

    const required = await mount({ clearable: false });
    expect(required.find("[data-test='loadout-picker-empty']").exists()).toBe(
      false,
    );
  });

  it("previews what is pointed at and lets go when the pointer leaves", async () => {
    const wrapper = await mount();

    await wrapper
      .findAll("[data-test='loadout-picker-option']")[2]
      .trigger("mouseenter");
    await wrapper
      .get("[data-test='loadout-picker-empty']")
      .trigger("mouseenter");
    await wrapper
      .get("[data-test='loadout-picker-options']")
      .trigger("mouseleave");

    expect(wrapper.emitted("preview")).toEqual([["gun-60"], [null]]);
    expect(wrapper.emitted("previewEnd")).toHaveLength(1);
  });

  it("closes on a press outside it, but not inside it or on a socket", async () => {
    const host = document.createElement("div");
    const socket = document.createElement("button");
    socket.className = "loadout-socket";
    document.body.append(host, socket);
    const wrapper = await mount({}, host);
    const press = (target: Element) =>
      target.dispatchEvent(new Event("pointerdown", { bubbles: true }));

    press(wrapper.get("[data-test='loadout-picker-options']").element);
    press(socket);
    expect(wrapper.emitted("close")).toBeUndefined();

    press(document.body);
    expect(wrapper.emitted("close")).toHaveLength(1);

    wrapper.unmount();
    host.remove();
    socket.remove();
  });

  it("leaves an Escape a control inside already answered", async () => {
    const wrapper = await mount();
    const event = new KeyboardEvent("keydown", {
      key: "Escape",
      bubbles: true,
      cancelable: true,
    });
    event.preventDefault();

    wrapper
      .get("[data-test='loadout-picker-search'] input")
      .element.dispatchEvent(event);

    expect(wrapper.emitted("close")).toBeUndefined();
  });

  it("closes on Escape and from its close button", async () => {
    const wrapper = await mount();

    await wrapper
      .get("[data-test='loadout-picker-search'] input")
      .trigger("keydown", { key: "Escape" });
    await wrapper.get("[data-test='loadout-picker-close']").trigger("click");

    expect(wrapper.emitted("close")).toHaveLength(2);
  });

  it("shows a figure and the change it makes", async () => {
    const wrapper = await mount({
      options: [
        {
          id: "cargo",
          name: "Cargo Module",
          figure: "32 SCU",
          delta: { label: "+16 SCU", tone: "better" },
        },
      ],
    });

    const delta = wrapper.get("[data-test='loadout-picker-delta']");
    expect(delta.text()).toBe("+16 SCU");
    expect(delta.classes()).toContain("loadout-picker__delta--better");
    expect(wrapper.text()).toContain("32 SCU");
  });

  it("puts its search under the caller's focus", async () => {
    const host = document.createElement("div");
    document.body.appendChild(host);
    const wrapper = await mount({}, host);

    (wrapper.vm as unknown as { focusSearch: () => void }).focusSearch();

    expect(document.activeElement?.tagName).toBe("INPUT");

    wrapper.unmount();
    host.remove();
  });

  it("fills its containing block as a sheet only when asked to", async () => {
    const panel = await mount();
    const sheet = await mount({ sheet: true });

    expect(panel.find(".loadout-picker--sheet").exists()).toBe(false);
    expect(sheet.find(".loadout-picker--sheet").exists()).toBe(true);
  });

  it("renders the caller's comparison under the list", async () => {
    const wrapper = await mountWithDefaults(Component, {
      props: { title: "Left wing", options: MANY },
      slots: {
        comparison: () => [h("p", { "data-test": "comparison" }, "x")],
      },
    });

    expect(
      wrapper
        .find(".loadout-picker__comparison [data-test='comparison']")
        .exists(),
    ).toBe(true);
  });
});
