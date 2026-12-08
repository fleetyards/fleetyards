<script lang="ts">
export default {
  name: "ModelPickerModal",
};
</script>

<script lang="ts" setup>
import Modal from "@/shared/components/AppModal/Inner/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import Chip from "@/shared/components/base/Chip/index.vue";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import {
  InputAlignmentsEnum,
  InputTypesEnum,
} from "@/shared/components/base/FormInput/types";
import Empty from "@/shared/components/Empty/index.vue";
import Loader from "@/shared/components/Loader/index.vue";
import Collapsed from "@/shared/components/Collapsed.vue";
import ManufacturerSelect from "@/frontend/components/base/ManufacturerSelect/index.vue";
import ClassificationSelect from "@/frontend/components/base/ModelClassificationSelect/index.vue";
import FocusSelect from "@/frontend/components/base/ModelFocusSelect/index.vue";
import SizeSelect from "@/frontend/components/base/ModelSizeSelect/index.vue";
import ProductionStatusSelect from "@/frontend/components/base/ProductionStatusSelect/index.vue";
import ModelCard from "@/frontend/components/Models/PickerModal/ModelCard/index.vue";
import {
  type ModelPickerBadge,
  type ModelPickerFilters,
  type ModelPickerSelection,
} from "@/frontend/components/Models/PickerModal/types";
import { EmptyVariantsEnum } from "@/shared/components/Empty/types";
import {
  ContainerSizeEnum,
  type ContainerFitQuery,
  type ModelOption,
  type ModelQuery,
  useModelOptions,
} from "@/services/fyApi";
import { useSessionStore } from "@/frontend/stores/session";
import { keepPreviousData } from "@tanstack/vue-query";
import { useI18n } from "@/shared/composables/useI18n";
import { useReducedMotion } from "@/shared/composables/useReducedMotion";
import { useMobile } from "@/shared/composables/useMobile";
import { useModalDirty } from "@/shared/components/AppModal/dirty";
import {
  BtnSizesEnum,
  BtnVariantsEnum,
} from "@/shared/components/base/Btn/types";
import { ChipStatesEnum } from "@/shared/components/base/Chip/types";
import debounce from "lodash.debounce";

type Props = {
  title: string;
  submitLabel: string;
  submitting?: boolean;
  // The stepper only earns its place where a list can hold the same ship twice.
  quantities?: boolean;
  max?: number;
  maxHint?: string;
  highlight?: `${ModelPickerBadge}`;
  // Ships the caller's list already holds: shown, named by `takenNote`, unpickable.
  takenSlugs?: string[];
  takenNote?: string;
  // What the caller's list can display at all - a cargo grid has nothing to draw
  // for a ship without one. Narrows every query the picker makes, and the filters
  // below only ever narrow it further.
  query?: ModelQuery;
  // Offers a load to carry as a filter: only ships every counted container fits
  // into are shown.
  containerFilter?: boolean;
  // The load the filter starts on. Editing it here only narrows or widens what
  // the picker offers - the list you opened it from keeps the load it had.
  containerFit?: ContainerFitQuery;
  // What the search field starts on, typed before the picker opened.
  initialSearch?: string;
  // Offers the hangar as a filter. Signed-out visitors have no hangar to filter
  // by, so they never see it.
  hangarFilter?: boolean;
  // One ship, picked by clicking it: no tray to review and no footer to confirm.
  single?: boolean;
};

const props = withDefaults(defineProps<Props>(), {
  submitting: false,
  quantities: false,
  max: undefined,
  maxHint: undefined,
  highlight: undefined,
  takenSlugs: () => [],
  takenNote: undefined,
  query: undefined,
  containerFilter: false,
  containerFit: undefined,
  initialSearch: "",
  hangarFilter: false,
  single: false,
});

const emit = defineEmits<{
  submit: [selection: ModelPickerSelection[]];
}>();

const PER_PAGE = "24";

const { t } = useI18n();

const sessionStore = useSessionStore();

const hangarOffered = computed(
  () => props.hangarFilter && sessionStore.isAuthenticated,
);

const search = ref<string>(props.initialSearch);
const searchTerm = ref<string>(props.initialSearch);
const manufacturerIn = ref<string[]>([]);
const classificationIn = ref<string[]>([]);
const hangarOnly = ref(false);
const focusIn = ref<string[]>([]);
const sizeIn = ref<string[]>([]);
const productionStatusIn = ref<string[]>([]);
const moreFiltersOpen = ref(false);

const { prefersReducedMotion } = useReducedMotion();

const mobile = useMobile();

// Per instance: the Teleport finds its target with a document-wide lookup, and
// a closing picker can still be in the DOM while the next one mounts.
const foldedFiltersId = `model-picker-folded-${useId()}`;
const foldedContainersId = `model-picker-folded-containers-${useId()}`;

// The cargo grid and trade route pickers pin flight-ready ships. Offering the
// filter there would let it override the pin and widen the list instead.
const productionStatusOffered = computed(
  () => !props.query?.productionStatusIn,
);

// On a phone the manufacturer, classification and hangar filters fold away
// too, so the count has to cover them or a folded pick goes unannounced.
const moreFiltersCount = computed(() => {
  const folded = [focusIn, sizeIn, productionStatusIn];

  if (mobile.value) {
    folded.push(manufacturerIn, classificationIn);
  }

  return (
    folded.filter((filter) => filter.value.length).length +
    (mobile.value && hangarOnly.value ? 1 : 0) +
    (mobile.value && containerFit.value ? 1 : 0)
  );
});

const moreFiltersLabel = computed(() =>
  mobile.value ? t("labels.filter") : t("modelPicker.actions.moreFilters"),
);

// The aria-label replaces the button's content as its name, badge included, so
// the count has to be spoken from here.
const moreFiltersAriaLabel = computed(() =>
  moreFiltersCount.value
    ? `${moreFiltersLabel.value} (${moreFiltersCount.value})`
    : moreFiltersLabel.value,
);

// The sizes the API knows, as the literal keys ContainerFitQuery declares - so
// the counts below index it without a cast, and a size added on the Ruby side
// reaches this filter without an edit.
const CONTAINER_SIZES = Object.values(ContainerSizeEnum);

// Left sparse rather than zero-filled: an empty counter reads as "none asked
// for", where a row of zeroes hides which sizes actually carry a load.
const containerCounts = ref<ContainerFitQuery>({ ...props.containerFit });

const containerCount = (size: `${ContainerSizeEnum}`) =>
  Number(containerCounts.value[size]) || 0;

const containerFit = computed<ContainerFitQuery | undefined>(() => {
  const fit: ContainerFitQuery = {};

  for (const size of CONTAINER_SIZES) {
    const quantity = containerCount(size);

    if (quantity > 0) {
      fit[size] = quantity;
    }
  }

  // Undefined rather than an empty map: the endpoint reads any present
  // containerFit as a load to check against, and an empty one fits nothing.
  return Object.keys(fit).length ? fit : undefined;
});

const page = ref(1);
const records = ref<ModelOption[]>([]);
const selection = ref<ModelPickerSelection[]>([]);

// A list the caller pinned stays the bound: picking inside it narrows to the
// overlap. An overlap of nothing still has to find nothing, and ransack reads
// an empty list as no filter at all, so it asks for a value no ship carries.
const NO_MATCH = ["-"];

const narrow = (pinned: string[] | undefined, picked: string[]) => {
  if (!pinned?.length) return picked;

  const overlap = picked.filter((value) => pinned.includes(value));
  return overlap.length ? overlap : NO_MATCH;
};

const queryParams = computed(() => {
  const q: ModelQuery = { ...props.query };

  // searchCont, not nameCont: it is aliased to name-or-slug-or-manufacturer, so
  // typing "anvil" finds the manufacturer's ships rather than nothing.
  if (searchTerm.value) {
    q.searchCont = searchTerm.value;
  }

  if (manufacturerIn.value.length) {
    q.manufacturerIn = narrow(
      props.query?.manufacturerIn,
      manufacturerIn.value,
    );
  }

  if (classificationIn.value.length) {
    q.classificationIn = narrow(
      props.query?.classificationIn,
      classificationIn.value,
    );
  }

  if (hangarOnly.value) {
    q.inHangar = true;
  }

  if (focusIn.value.length) {
    q.focusIn = narrow(props.query?.focusIn, focusIn.value);
  }

  if (sizeIn.value.length) {
    q.sizeIn = narrow(props.query?.sizeIn, sizeIn.value);
  }

  if (productionStatusOffered.value && productionStatusIn.value.length) {
    q.productionStatusIn = productionStatusIn.value;
  }

  return {
    page: String(page.value),
    perPage: PER_PAGE,
    q,
    containerFit: containerFit.value,
  };
});

const { data, isFetching, isLoading } = useModelOptions(queryParams, {
  query: {
    refetchOnWindowFocus: false,
    // Without it `data` is undefined for the length of every fetch, and the
    // result count, `hasMore` and the sentinel it mounts all flicker off and
    // back on between pages. The accumulator below is keyed on the response's
    // own page, so holding the previous one costs nothing.
    placeholderData: keepPreviousData,
  },
});

/**
 * Which page arrived decides whether this response extends the list or replaces
 * it, and the response says so itself. Reading `page` here instead would append
 * a stale page-2 payload onto a list a filter change had already reset to 1.
 */
watch(
  data,
  (response) => {
    if (!response) return;

    if ((response.meta.pagination?.currentPage ?? 1) <= 1) {
      records.value = response.items;
      return;
    }

    const existing = new Set(records.value.map((item) => item.id));
    records.value = [
      ...records.value,
      ...response.items.filter((item) => !existing.has(item.id)),
    ];
  },
  { immediate: true },
);

const totalPages = computed(() => data.value?.meta.pagination?.totalPages ?? 1);

const totalCount = computed(
  () => data.value?.meta.pagination?.totalCount ?? records.value.length,
);

const hasMore = computed(() => page.value < totalPages.value);

const loading = computed(() => isLoading.value || isFetching.value);

// Only the first page of a new query blanks the grid. Paging in more never does,
// and neither does re-filtering: the list you were reading stays put, dimmed,
// until its replacement is ready.
const initialLoading = computed(() => loading.value && !records.value.length);

const refreshing = computed(
  () => loading.value && page.value === 1 && !!records.value.length,
);

const applySearch = debounce((value: string) => {
  searchTerm.value = value;
  page.value = 1;
}, 300);

watch(search, (value) => {
  applySearch(value);
});

watch(
  [
    manufacturerIn,
    classificationIn,
    hangarOnly,
    focusIn,
    sizeIn,
    productionStatusIn,
    containerFit,
  ],
  () => {
    page.value = 1;
  },
);

const filtersActive = computed(
  () =>
    !!searchTerm.value ||
    !!manufacturerIn.value.length ||
    !!classificationIn.value.length ||
    hangarOnly.value ||
    !!moreFiltersCount.value ||
    !!containerFit.value,
);

const pickedFilters = computed<ModelPickerFilters>(() => ({
  manufacturerIn: manufacturerIn.value,
  classificationIn: classificationIn.value,
  focusIn: focusIn.value,
  sizeIn: sizeIn.value,
  productionStatusIn: productionStatusOffered.value
    ? productionStatusIn.value
    : [],
}));

const resetFilters = () => {
  search.value = "";
  searchTerm.value = "";
  manufacturerIn.value = [];
  classificationIn.value = [];
  hangarOnly.value = false;
  focusIn.value = [];
  sizeIn.value = [];
  productionStatusIn.value = [];
  containerCounts.value = {};
  page.value = 1;
};

const loadMore = () => {
  if (!hasMore.value || loading.value) return;

  page.value += 1;
};

/**
 * The scroll container is the modal's body, not the window, so the observer has
 * to be rooted there for `rootMargin` to buy any prefetch at all - against the
 * viewport the ancestor's clip rect is not expanded and the sentinel only counts
 * as visible once it is already on screen. Falls back to the viewport if the
 * modal chrome ever stops providing that element.
 */
const sentinel = ref<HTMLElement | null>(null);

let observer: IntersectionObserver | null = null;

const observe = () => {
  observer?.disconnect();
  observer = null;

  if (!sentinel.value) return;

  // eslint-disable-next-line compat/compat
  observer = new IntersectionObserver(
    (entries) => {
      if (entries[0]?.isIntersecting) loadMore();
    },
    {
      root: sentinel.value.closest(".modal-body"),
      rootMargin: "300px",
    },
  );

  observer.observe(sentinel.value);
};

watch(sentinel, observe);

// A page of cards can be shorter than the gap the sentinel needs to leave the
// root, and an observer only reports changes. Re-observing asks it again.
watch(records, () => {
  if (!observer || !sentinel.value) return;

  observer.unobserve(sentinel.value);
  observer.observe(sentinel.value);
});

onUnmounted(() => {
  observer?.disconnect();
  observer = null;
});

const takenSet = computed(() => new Set(props.takenSlugs));

const selectedIds = computed(
  () => new Set(selection.value.map((item) => item.option.id)),
);

const selectedTotal = computed(() =>
  selection.value.reduce((sum, item) => sum + item.quantity, 0),
);

// Copies count against the cap wherever quantities are offered: eight of one ship
// fills a hangar picker's budget the same way eight different ones do.
const atMax = computed(
  () => props.max !== undefined && selectedTotal.value >= props.max,
);

const cardDisabled = (option: ModelOption) =>
  takenSet.value.has(option.slug) ||
  (atMax.value && !selectedIds.value.has(option.id));

const quantityFor = (id: string) =>
  selection.value.find((item) => item.option.id === id)?.quantity ?? 1;

const toggle = (option: ModelOption) => {
  if (props.single) {
    if (takenSet.value.has(option.slug)) return;

    emit("submit", [{ option, quantity: 1 }]);
    return;
  }

  if (selectedIds.value.has(option.id)) {
    remove(option.id);
    return;
  }

  if (cardDisabled(option)) return;

  selection.value = [...selection.value, { option, quantity: 1 }];
};

const remove = (id: string) => {
  selection.value = selection.value.filter((item) => item.option.id !== id);
};

const changeQuantity = (id: string, by: number) => {
  if (by > 0 && atMax.value) return;

  selection.value = selection.value.map((item) =>
    item.option.id === id
      ? { ...item, quantity: Math.max(1, item.quantity + by) }
      : item,
  );
};

const clearSelection = () => {
  selection.value = [];
};

const save = () => {
  if (!selection.value.length) return;

  emit("submit", selection.value);
};

// The search and filters only narrow what is shown, so a pick is the one edit
// that closing the modal would lose. Whoever handles the submit closes with
// force once the pick has been used, so a save that fails still asks.
useModalDirty(() => !props.single && selection.value.length > 0);
</script>

<template>
  <Modal :title="title" flush>
    <!-- Enter belongs to the search and the quantity fields; only the button saves. -->
    <form
      class="model-picker"
      :class="{
        'model-picker--folded': mobile,
        'model-picker--tray': !single && selection.length,
      }"
      @submit.prevent
    >
      <div class="model-picker__header">
        <div class="model-picker__toolbar">
          <FormInput
            v-model="search"
            name="model-picker-search"
            class="model-picker__search"
            :label="t('modelPicker.labels.search')"
            :placeholder="t('modelPicker.labels.search')"
            icon="fa-light fa-magnifying-glass"
            autofocus
            no-label
            clearable
          />

          <!--
            One set of fields that moves into the folded panel on a phone,
            rather than a copy per layout that could drift apart.
          -->
          <Teleport :to="`#${foldedFiltersId}`" :disabled="!mobile" defer>
            <ManufacturerSelect
              v-model="manufacturerIn"
              class="model-picker__filter"
              name="model-picker-manufacturer"
            />

            <ClassificationSelect
              v-model="classificationIn"
              class="model-picker__filter"
              name="model-picker-classification"
            />

            <Btn
              v-if="hangarOffered"
              class="model-picker__hangar"
              :active="hangarOnly"
              data-test="model-picker-hangar-only"
              @click="hangarOnly = !hangarOnly"
            >
              {{ t("modelPicker.labels.hangarOnly") }}
            </Btn>
          </Teleport>

          <Btn
            class="model-picker__more-filters"
            :active="moreFiltersOpen"
            :aria-expanded="moreFiltersOpen"
            aria-controls="model-picker-more-filters"
            v-tooltip="moreFiltersLabel"
            :aria-label="moreFiltersAriaLabel"
            data-test="model-picker-more-filters"
            @click="moreFiltersOpen = !moreFiltersOpen"
          >
            <i v-if="moreFiltersCount" class="fa-solid fa-filter" />
            <i v-else class="fa-regular fa-filter" />
            <span v-if="moreFiltersCount" class="model-picker__filter-count">
              {{ moreFiltersCount }}
            </span>
          </Btn>
        </div>

        <!--
          Behind a toggle because the header is sticky: the filters wrap to
          several rows on a phone and leave no room for the ships under them,
          so there every filter but the search folds away.
        -->
        <Collapsed
          id="model-picker-more-filters"
          :visible="moreFiltersOpen"
          :duration="prefersReducedMotion ? 1 : 200"
        >
          <div class="model-picker__toolbar model-picker__toolbar--more">
            <div :id="foldedFiltersId" class="model-picker__folded" />

            <FocusSelect
              v-model="focusIn"
              class="model-picker__filter"
              name="model-picker-focus"
            />

            <SizeSelect
              v-model="sizeIn"
              class="model-picker__filter"
              name="model-picker-size"
            />

            <ProductionStatusSelect
              v-if="productionStatusOffered"
              v-model="productionStatusIn"
              class="model-picker__filter"
              name="model-picker-production-status"
            />
          </div>

          <div :id="foldedContainersId" />
        </Collapsed>

        <Teleport
          v-if="containerFilter"
          :to="`#${foldedContainersId}`"
          :disabled="!mobile"
          defer
        >
          <div class="model-picker__containers">
            <span class="model-picker__containers-label">
              {{ t("modelPicker.labels.containerFit") }}
            </span>
            <FormInput
              v-for="size in CONTAINER_SIZES"
              :key="size"
              v-model.number="containerCounts[size]"
              class="model-picker__container"
              :class="{
                'model-picker__container--set': containerCount(size) > 0,
              }"
              :name="`model-picker-container-${size}`"
              :label="`${size} SCU`"
              :type="InputTypesEnum.NUMBER"
              :min="0"
              :step="1"
              :alignment="InputAlignmentsEnum.RIGHT"
            />
          </div>
        </Teleport>

        <div class="model-picker__summary">
          <span class="model-picker__count">
            {{ t("modelPicker.labels.results", { count: totalCount }) }}
          </span>
          <span v-if="atMax && maxHint" class="model-picker__hint">
            {{ maxHint }}
          </span>
          <Btn
            v-if="filtersActive"
            class="model-picker__reset"
            :variant="BtnVariantsEnum.BARE"
            :size="BtnSizesEnum.XS"
            @click="resetFilters"
          >
            {{ t("modelPicker.actions.resetFilters") }}
          </Btn>
          <slot name="filter-actions" :filters="pickedFilters" />
        </div>
      </div>

      <Loader v-if="initialLoading" :loading="true" inline />

      <div
        v-else-if="records.length"
        class="model-picker__grid"
        :class="{ 'model-picker__grid--refreshing': refreshing }"
      >
        <ModelCard
          v-for="option in records"
          :key="option.id"
          :option="option"
          :highlight="highlight"
          :quantities="quantities"
          :selected="selectedIds.has(option.id)"
          :quantity="quantityFor(option.id)"
          :disabled="cardDisabled(option)"
          :note="takenSet.has(option.slug) ? takenNote : undefined"
          @toggle="toggle(option)"
          @increase="changeQuantity(option.id, 1)"
          @decrease="changeQuantity(option.id, -1)"
        />
      </div>

      <Empty
        v-if="!loading && !records.length"
        :variant="EmptyVariantsEnum.DEFAULT"
        :name="t('models.name')"
        inline
        hide-actions
      />

      <div v-if="hasMore" ref="sentinel" class="model-picker__more">
        <Btn
          :loading="loading"
          :variant="BtnVariantsEnum.BARE"
          @click="loadMore"
        >
          {{ t("actions.loadMore") }}
        </Btn>
      </div>

      <!--
        Stuck to the bottom of the scroll area rather than living in the modal's
        footer. The footer never shrinks, so a tray of chips there would take its
        whole height out of the grid, which on a phone leaves almost nothing to
        scroll. Here it costs the grid height it uses and stays in view while you
        scroll, which is the whole point of it.
      -->
      <div v-if="!single && selection.length" class="model-picker__tray">
        <Chip
          v-for="item in selection"
          :key="item.option.id"
          :state="ChipStatesEnum.INCLUDED"
          :count="item.quantity > 1 ? item.quantity : undefined"
          @toggle="remove(item.option.id)"
        >
          {{ item.option.name }}
        </Chip>
      </div>
    </form>

    <template v-if="!single" #footer-start>
      <span class="model-picker__selected">
        {{ t("modelPicker.labels.selected", { count: selectedTotal }) }}
      </span>
    </template>
    <template v-if="!single" #footer>
      <Btn
        v-if="selection.length"
        :variant="BtnVariantsEnum.GHOST"
        @click="clearSelection"
      >
        {{ t("modelPicker.actions.clearSelection") }}
      </Btn>
      <Btn
        :loading="submitting"
        :disabled="!selection.length"
        data-test="model-picker-submit"
        @click="save"
      >
        {{ submitLabel }}
      </Btn>
    </template>
  </Modal>
</template>

<style scoped>
@reference "../../../../entrypoints/tailwind.css";

/* ---------- header ----------
   Search, filters and the result count all stay reachable while the grid scrolls
   under them, so the fill has to be opaque: --color-surface is 90% alpha and the
   cards would show through it. --color-gray-darker is that colour at full
   strength. */
/* The body is flush, so the header and the tray can meet its edges: sticky
   inside a padded scroller they stopped short of them, and the grid showed
   through the gap. Both run out to the edges and pad back in. */
.model-picker {
  padding: 0 var(--modal-gutter, 24px) 24px;
}

.model-picker--tray {
  padding-bottom: 0;
}

.model-picker__header {
  @apply bg-gray-darker sticky top-0 z-[3];
  margin: 0 calc(-1 * var(--modal-gutter, 24px));
  padding: 20px var(--modal-gutter, 24px) 0;
}

.model-picker__toolbar {
  @apply flex flex-wrap items-start gap-3;
}

.model-picker__search {
  @apply min-w-[240px] flex-1;
}

.model-picker__filter {
  @apply min-w-[200px] flex-1;
}

/* Folded, the search shares its row with the filter toggle alone, and at 240px
   the toggle would drop to a row of its own on the narrowest screens. Keyed on
   the same flag as the Teleport rather than a media query, so the two cannot
   disagree at the breakpoint. */
.model-picker--folded .model-picker__search {
  @apply min-w-0;
}

/*
 * The filter sidebar opens these over a flat panel; here they open over a grid of
 * ship photos, and the 95%-alpha list fill plus the fully transparent search row
 * both let the images through. Opaque in this modal only - the component is
 * shared, and nowhere else has this behind it.
 */
.model-picker__filter :deep(.base-select-items-wrapper) {
  background-color: var(--color-gray-darker, #272b30);
}

/* Matched to the fields it stands next to rather than sized by its own text, so
   the toolbar reads as one row. */
.model-picker__hangar,
.model-picker__more-filters {
  @apply self-stretch;
}

/* Lets the moved fields wrap with the rest of the row they land in. */
.model-picker__folded {
  display: contents;
}

/* Inside the element Collapsed animates, not on it: it holds the animated
   element's padding at zero until the end, and the row would jump down. */
.model-picker__toolbar--more {
  padding-top: 12px;
}

.model-picker__filter-count {
  @apply text-gold font-semibold;
  font-variant-numeric: tabular-nums;
}

/* ---------- container filter ----------
   A row of narrow counters, one per size, that wraps rather than scrolls: the
   modal is wide but a phone fits three of them across. */
.model-picker__containers {
  @apply flex flex-wrap items-end gap-2;
  padding-top: 12px;
}

.model-picker__containers-label {
  @apply text-muted text-[13px];
  /* Level with the fields' labels, not with the inputs the flex row bottom-aligns. */
  @apply self-center;
}

.model-picker__container {
  @apply w-[4.5rem] shrink-0;
}

/* Which sizes are actually being asked for, readable without comparing seven
   numbers: an empty counter is silent, a filled one is marked. */
.model-picker__container--set :deep(input) {
  @apply text-gold font-semibold;
  border-color: var(--color-gold);
}

.model-picker__summary {
  @apply flex items-center gap-3;
  padding: 2px 0 12px;
}

.model-picker__count {
  @apply text-muted text-[13px];
  font-variant-numeric: tabular-nums;
}

/* Why the rest of the grid went out of reach, next to the count that no longer
   describes what you can pick from. */
.model-picker__hint {
  @apply text-gold text-[13px];
}

.model-picker__reset {
  @apply ml-auto;
}

/* ---------- grid ----------
   auto-fill from 220px: four across the wide modal and fewer as it narrows,
   without a breakpoint per column count. */
.model-picker__grid {
  @apply grid gap-3;
  grid-template-columns: repeat(auto-fill, minmax(220px, 1fr));
}

/* At least two across once folded, where 220px would leave a phone with one.
   The min() holds two below 312px, where two 150px cards and the gap no longer
   fit; a tablet still gets three or more. */
.model-picker--folded .model-picker__grid {
  grid-template-columns: repeat(
    auto-fill,
    minmax(min(150px, calc((100% - 12px) / 2)), 1fr)
  );
}

/* Re-filtering leaves the old results readable rather than blanking the grid,
   but marks them as no longer current. */
.model-picker__grid--refreshing {
  @apply pointer-events-none opacity-50;
  transition: opacity 150ms ease-in-out;
}

.model-picker__more {
  @apply flex justify-center;
  padding-top: 12px;
}

/* ---------- selection tray ----------
   Capped and scrollable so thirty chips cannot eat the whole grid, and opaque for
   the same reason the header is: the cards scroll behind it. */
.model-picker__tray {
  @apply bg-gray-darker sticky bottom-0 z-[3];
  @apply flex max-h-[84px] flex-wrap gap-2 overflow-y-auto;
  border-top: 1px solid var(--color-edge-faint, rgb(122 130 136 / 0.16));
  margin: 12px calc(-1 * var(--modal-gutter, 24px)) 0;
  padding: 12px var(--modal-gutter, 24px);
}

/* ---------- footer ---------- */
.model-picker__selected {
  @apply text-[15px];
  font-variant-numeric: tabular-nums;
}

@media (prefers-reduced-motion: reduce) {
  .model-picker__grid--refreshing {
    transition-duration: 1ms;
  }
}
</style>
