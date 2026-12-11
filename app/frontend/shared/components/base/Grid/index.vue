<script lang="ts">
export default {
  name: "BaseGrid",
};
</script>

<script lang="ts" setup generic="T">
import Sortable from "sortablejs";
import { useReportListGeometry } from "@/shared/composables/useListGeometry";
import type { ComponentPublicInstance } from "vue";

type Props = {
  records: T[];
  primaryKey: keyof T;
  // `compact` holds a card more per row than `3` does, for records with less
  // to show than a ship.
  gridBase?: "2" | "3" | "compact";
  filterVisible?: boolean;
  // Drag to rearrange. The handle is a selector inside the card, so the card
  // itself stays a link rather than becoming something you cannot click.
  sortable?: boolean;
  sortHandle?: string;
};

const props = withDefaults(defineProps<Props>(), {
  gridBase: "3",
  filterVisible: false,
  sortable: false,
  sortHandle: undefined,
});

// The keys in the order they now sit in. The caller owns the list, so it is the
// one that writes the new order and says what to do if that fails.
// The new order, and the key of the record that was dragged: an order alone
// cannot say which of two swapped neighbours moved.
const emit = defineEmits<{ sort: [keys: string[], moved: string] }>();

const gridClasses = computed(() => {
  if (props.gridBase === "compact") {
    return props.filterVisible
      ? "col-12 col-sm-6 col-md-4 col-lg-3 col-xxl-2"
      : "col-12 col-sm-6 col-md-4 col-lg-3 col-xl-2";
  }

  if (props.gridBase === "3") {
    return `col-12 col-md-6 col-lg-4 ${gridClassesWithFilter.value}`;
  }

  return `col-12 col-lg-6 ${gridClassesWithFilter.value}`;
});

// No five-column step: every count left divides 12, so the grid page sizes
// (multiples of 12) fill every row.
const gridClassesWithFilter = computed(() => {
  if (props.filterVisible) {
    return "col-xxl-3 col-3xl-2";
  }

  return "col-xl-3 col-xxl-2";
});

const cssClasses = computed(() => {
  return `fade-list-item base-grid__cell ${gridClasses.value}`;
});

// The transition group measures the cards on every render, so a second render in
// the same update measures them where they already moved to and nothing glides.
// After the flush, the new records get a render of their own.
const shownRecords = shallowRef(props.records);

watch(
  () => props.records,
  (records) => {
    shownRecords.value = records;
  },
  { flush: "post" },
);

const primaryValue = (record: T) => {
  return record[props.primaryKey] as string | number;
};

// The transition group is a component, so the row it renders is reached through
// its root rather than by the ref itself.
const cells = ref<ComponentPublicInstance>();

// What the placeholder cards of the next load stand as tall as. A card's height
// is its content's - a longer name, an open details panel, the column count at
// this width - so the card itself is the only thing that knows.
const { report } = useReportListGeometry("card", cells, {
  ready: () => !!props.records.length,
  // The card, not the cell around it: a cell carries the card's outer margin as
  // well, and a placeholder given that height would stand taller than the card
  // it stands in for by exactly that margin.
  pick: (host) =>
    host.querySelector<HTMLElement>(".base-grid__cell")?.firstElementChild,
});

// The filter panel takes a column away from the grid, which makes every card in
// it narrower and most of them taller.
watch(() => props.filterVisible, report);

type CellBox = { left: number; top: number; width: number; height: number };

const cellBox = (cell: HTMLElement): CellBox => ({
  left: cell.offsetLeft,
  top: cell.offsetTop,
  width: cell.offsetWidth,
  height: cell.offsetHeight,
});

const cellBoxes = new Map<Element, CellBox>();

// Read before the patch: by the time one card leaves, another that left ahead
// of it is already out of flow and the rest have moved.
onBeforeUpdate(() => {
  const container = cells.value?.$el as HTMLElement | undefined;

  cellBoxes.clear();

  for (const cell of container?.children ?? []) {
    cellBoxes.set(cell, cellBox(cell as HTMLElement));
  }
});

// A leaving card goes out of flow where it stood, so the others close the gap
// while it fades.
const pinLeavingCell = (el: Element) => {
  const cell = el as HTMLElement;
  const { left, top, width, height } = cellBoxes.get(cell) ?? cellBox(cell);

  Object.assign(cell.style, {
    position: "absolute",
    left: `${left}px`,
    top: `${top}px`,
    width: `${width}px`,
    height: `${height}px`,
    margin: "0",
    pointerEvents: "none",
  });
};

let sortableInstance: Sortable | null = null;

const initSortable = () => {
  sortableInstance?.destroy();
  sortableInstance = null;

  const container = cells.value?.$el as HTMLElement | undefined;

  if (!props.sortable || !container) {
    return;
  }

  sortableInstance = Sortable.create(container, {
    animation: 150,
    handle: props.sortHandle,
    draggable: ".base-grid__cell",
    onEnd: (event) => {
      const { item, oldIndex, newIndex } = event;

      if (oldIndex === undefined || newIndex === undefined) return;
      if (oldIndex === newIndex) return;

      /*
       * Sortable moves the node itself, and this list is a transition-group --
       * two things writing the same children. So the move is undone here and
       * the order goes out as state instead: the caller re-renders it, and the
       * cards animate between the two positions rather than jumping because
       * Vue's idea of where they are disagrees with the DOM's.
       */
      item.remove();
      container.insertBefore(item, container.children[oldIndex] ?? null);

      const keys = props.records.map((record) => String(primaryValue(record)));
      const [moved] = keys.splice(oldIndex, 1);
      keys.splice(newIndex, 0, moved);

      emit("sort", keys, moved);
    },
  });
};

watch(
  [() => props.sortable, () => props.sortHandle, () => props.records.length],
  () => void nextTick(initSortable),
);

onMounted(() => void nextTick(initSortable));

onUnmounted(() => {
  sortableInstance?.destroy();
  sortableInstance = null;
});
</script>

<template>
  <transition-group
    ref="cells"
    name="fade-list"
    class="row base-grid"
    tag="div"
    :appear="true"
    @before-leave="pinLeavingCell"
  >
    <div
      v-for="(record, index) in shownRecords"
      :key="primaryValue(record)"
      :class="cssClasses"
    >
      <slot :record="record" :index="index" />
    </div>
  </transition-group>
</template>

<style lang="scss" scoped>
/*
 * Equal-height cards are the grid's job, not the card's. A percentage height on
 * the panel itself resolves against this cell - including any sibling above it -
 * so a card with a heading beside it overflowed. Stretching from here needs no
 * percentage: the cell is already stretched to the tallest in its flex line, and
 * the card grows to fill what is left.
 */
.base-grid {
  position: relative;
}

.base-grid__cell {
  display: flex;
  flex-direction: column;
}

/* 1 0 auto, not 1: grow to fill the cell, but never shrink below the content's
   own height. `flex: 1` sets a zero basis, which relies on min-height:auto alone
   to stop a tall card being squeezed. */
.base-grid__cell > :deep(*) {
  flex: 1 0 auto;
}
</style>
