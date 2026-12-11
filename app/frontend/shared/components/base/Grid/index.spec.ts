import { config } from "@vue/test-utils";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { beforeEach, describe, expect, it, vi } from "vitest";
import type Sortable from "sortablejs";
import Component from "./index.vue";

// Captured so the drag can be played back: jsdom has no pointer, so the only
// way to reach onEnd is the options Sortable was created with.
let options: Sortable.Options | undefined;
const destroy = vi.fn();

vi.mock("sortablejs", () => ({
  default: {
    create: vi.fn((_el: HTMLElement, opts: Sortable.Options) => {
      options = opts;
      return { destroy };
    }),
  },
}));

type Squadron = { id: string };

const records: Squadron[] = [{ id: "a" }, { id: "b" }, { id: "c" }];

// The component is generic over its record type, and a generic SFC does not
// satisfy the constructor signature the mount helper is typed against -- so the
// cast goes in here once, and the two things this file actually reads off the
// wrapper are named rather than left as `never`.
type GridWrapper = {
  element: HTMLElement;
  emitted: (name: string) => unknown[][] | undefined;
};

const mountGrid = async (rows: Squadron[] = records, sortable = true) =>
  (await mountWithDefaults(
    Component as never,
    {
      props: {
        records: rows,
        primaryKey: "id",
        sortable,
        sortHandle: ".grip",
      },
      attachTo: document.body,
    } as never,
  )) as unknown as GridWrapper;

/*
 * The drag reports where a card came from and where it went. What the grid does
 * with that is the part worth pinning: the order it hands back, and the fact
 * that it does not leave the moved node where Sortable put it -- this list is a
 * transition-group, and two things writing the same children is what makes a
 * card jump.
 */
describe("BaseGrid", () => {
  beforeEach(() => {
    options = undefined;
    destroy.mockClear();
  });

  it("arms nothing when it is not sortable", async () => {
    await mountGrid(records, false);

    expect(options).toBeUndefined();
  });

  it("drags by the handle it was given", async () => {
    await mountGrid();

    expect(options?.handle).toBe(".grip");
  });

  it("reports the keys in the order they now sit in", async () => {
    const wrapper = await mountGrid();
    const cells = wrapper.element.querySelectorAll(".base-grid__cell");

    options?.onEnd?.({
      item: cells[0],
      oldIndex: 0,
      newIndex: 2,
    } as never);

    expect(wrapper.emitted("sort")?.[0]).toEqual([["b", "c", "a"], "a"]);
  });

  it("reports a move back up the list", async () => {
    const wrapper = await mountGrid();
    const cells = wrapper.element.querySelectorAll(".base-grid__cell");

    options?.onEnd?.({
      item: cells[2],
      oldIndex: 2,
      newIndex: 0,
    } as never);

    expect(wrapper.emitted("sort")?.[0]).toEqual([["c", "a", "b"], "c"]);
  });

  it("says nothing when the card came back where it started", async () => {
    const wrapper = await mountGrid();
    const cells = wrapper.element.querySelectorAll(".base-grid__cell");

    options?.onEnd?.({
      item: cells[1],
      oldIndex: 1,
      newIndex: 1,
    } as never);

    expect(wrapper.emitted("sort")).toBeUndefined();
  });

  // Sortable has already moved the node by the time onEnd runs. Left there, the
  // DOM and Vue disagree about where every card after it sits.
  it("puts the node back so the render owns the order", async () => {
    const wrapper = await mountGrid();
    // The transition-group renders the row itself, so the root is the container.
    const container = wrapper.element as HTMLElement;
    const cells = container.querySelectorAll(".base-grid__cell");
    const moved = cells[0];

    // What the drag did to the DOM before handing back to us.
    moved.remove();
    container.appendChild(moved);

    options?.onEnd?.({ item: moved, oldIndex: 0, newIndex: 2 } as never);

    expect(Array.from(container.children).indexOf(moved)).toBe(0);
  });

  it("pins leaving cards where they stood, so the rest can close the gap", async () => {
    const stubs = config.global.stubs;
    config.global.stubs = { ...stubs, "transition-group": false };

    const left = vi
      .spyOn(HTMLElement.prototype, "offsetLeft", "get")
      .mockImplementation(function (this: HTMLElement) {
        return Array.from(this.parentElement?.children ?? []).filter(
          (cell) =>
            cell.compareDocumentPosition(this) &
              Node.DOCUMENT_POSITION_FOLLOWING &&
            (cell as HTMLElement).style.position !== "absolute",
        ).length;
      });

    const wrapper = (await mountWithDefaults(
      Component as never,
      {
        props: { records, primaryKey: "id" },
      } as never,
    )) as unknown as GridWrapper & {
      setProps: (props: { records: Squadron[] }) => Promise<void>;
    };

    await wrapper.setProps({ records: [records[2]] });

    const pinned = Array.from(
      wrapper.element.querySelectorAll<HTMLElement>(".base-grid__cell"),
    ).filter((cell) => cell.style.position === "absolute");

    expect(pinned.map((cell) => cell.style.left)).toEqual(["0px", "1px"]);

    left.mockRestore();
    config.global.stubs = stubs;
  });

  it("glides the remaining cards when its parent renders twice in one update", async () => {
    const stubs = config.global.stubs;
    config.global.stubs = { ...stubs, "transition-group": false };

    const styles = vi.spyOn(window, "getComputedStyle").mockReturnValue({
      transitionDelay: "0s",
      transitionDuration: "0.25s",
      transitionProperty: "transform",
    } as CSSStyleDeclaration);
    const rect = vi
      .spyOn(HTMLElement.prototype, "getBoundingClientRect")
      .mockImplementation(function (this: HTMLElement) {
        const inFlow = Array.from(this.parentElement?.children ?? []).filter(
          (cell) => (cell as HTMLElement).style.position !== "absolute",
        );

        return new DOMRect(inFlow.indexOf(this) * 100, 0, 100, 100);
      });

    const list = ref(records);
    const renders = ref(0);

    const Sibling = defineComponent({
      props: { list: { type: Array, required: true } },
      setup(props) {
        watch(
          () => props.list,
          () => {
            renders.value += 1;
          },
        );

        return () => null;
      },
    });

    const Parent = defineComponent(() => () => [
      h(Component as never, {
        records: list.value,
        primaryKey: "id",
        "data-renders": renders.value,
      }),
      h(Sibling, { list: list.value }),
    ]);

    const wrapper = await mountWithDefaults(Parent);

    list.value = [records[2]];
    await nextTick();

    expect(renders.value).toBe(1);
    expect(
      wrapper.findAll(".fade-list-move:not(.fade-list-leave-active)"),
    ).toHaveLength(1);

    rect.mockRestore();
    styles.mockRestore();
    config.global.stubs = stubs;
  });

  // Every step divides 12, so the page sizes (multiples of 12) fill each row.
  describe("compact", () => {
    const cellClasses = async (filterVisible: boolean) => {
      const wrapper = (await mountWithDefaults(
        Component as never,
        {
          props: {
            records,
            primaryKey: "id",
            gridBase: "compact",
            filterVisible,
          },
        } as never,
      )) as unknown as GridWrapper;

      return Array.from(
        wrapper.element.querySelector(".base-grid__cell")?.classList || [],
      );
    };

    it("holds four cards where the default grid holds three", async () => {
      const classes = await cellClasses(false);

      expect(classes).toContain("col-lg-3");
      expect(classes).not.toContain("col-lg-4");
    });

    it("waits for a wider screen to reach six while the filter is open", async () => {
      expect(await cellClasses(false)).toContain("col-xl-2");

      const classes = await cellClasses(true);

      expect(classes).not.toContain("col-xl-2");
      expect(classes).toContain("col-xxl-2");
    });
  });
});
