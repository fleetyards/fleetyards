<script lang="ts">
export default {
  name: "CargoGridsModelsSearch",
};
</script>

<script lang="ts" setup>
import { useDebounceFn } from "@vueuse/core";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import { CARGO_GRID_MODELS_QUERY } from "@/frontend/components/CargoGrids/Models/query";
import {
  type ContainerFitQuery,
  type ModelOption,
  useModelOptions,
} from "@/services/fyApi";
import { useI18n } from "@/shared/composables/useI18n";

type Props = {
  // The grid already holds these: listed, marked, not to be added again.
  taken: string[];
  // Only ships this load fits into are found.
  containerFit?: ContainerFitQuery;
  disabled?: boolean;
};

const props = withDefaults(defineProps<Props>(), {
  containerFit: undefined,
  disabled: false,
});

const emit = defineEmits<{
  add: [slug: string];
  browse: [];
}>();

const search = defineModel<string>({ default: "" });

const MIN_LENGTH = 2;

const SHOWN = 8;

// More than are shown, so the ships named like the search can be put first.
const PER_PAGE = "24";

const { t } = useI18n();

const query = computed(() => search.value.trim());

const term = ref("");

const open = ref(false);

const active = ref(-1);

// An empty map reads as a load that fits nothing.
const fit = computed(() =>
  Object.keys(props.containerFit ?? {}).length ? props.containerFit : undefined,
);

const {
  data,
  isFetching,
  isError: errored,
  isPaused,
  isPlaceholderData,
  refetch,
} = useModelOptions(
  computed(() => ({
    page: "1",
    perPage: PER_PAGE,
    q: { ...CARGO_GRID_MODELS_QUERY, searchCont: term.value },
    containerFit: fit.value,
  })),
  {
    query: {
      enabled: computed(() => term.value.length >= MIN_LENGTH),
      refetchOnWindowFocus: false,
    },
  },
);

// The search matches manufacturers too, and the answer is sorted by name.
const rank = ({ name }: ModelOption) => {
  const position = name.toLowerCase().indexOf(term.value.toLowerCase());

  if (position < 0) return 2;

  return position === 0 ? 0 : 1;
};

const results = computed<ModelOption[]>(() =>
  [...(data.value?.items ?? [])]
    .sort((a, b) => rank(a) - rank(b))
    .slice(0, SHOWN),
);

const hasMore = computed(
  () => (data.value?.meta.pagination?.totalCount ?? 0) > results.value.length,
);

const isTaken = (option: ModelOption) => props.taken.includes(option.slug);

const answered = computed(
  () =>
    term.value === query.value && !isFetching.value && !isPlaceholderData.value,
);

// Offline, a search waits rather than fails.
const failed = computed(
  () => term.value === query.value && (errored.value || isPaused.value),
);

const showList = computed(() => open.value && query.value.length >= MIN_LENGTH);

// The best match is highlighted from the start, so what Enter adds is always
// on screen.
watch(
  [results, () => props.taken],
  () => {
    active.value = results.value.findIndex((option) => !isTaken(option));
  },
  { immediate: true },
);

const list = useTemplateRef<HTMLElement>("list");

watch(active, async () => {
  await nextTick();
  list.value
    ?.querySelector(".cargo-grid-search__option--active")
    ?.scrollIntoView({ block: "nearest" });
});

const searchNow = () => {
  term.value = query.value;
};

const searchSoon = useDebounceFn(searchNow, 200);

const onInput = (value?: string | number | null) => {
  search.value = String(value ?? "");
  open.value = true;
  void searchSoon();
};

const add = (option: ModelOption) => {
  if (props.disabled || isTaken(option)) return;

  open.value = false;
  search.value = "";
  term.value = "";
  emit("add", option.slug);
};

// Pressed before the list has answered, Enter only shows the list: nothing is
// added that the reader has not seen.
const submit = () => {
  if (query.value.length < MIN_LENGTH) return;

  if (failed.value && showList.value) {
    void refetch();
    return;
  }

  if (!showList.value || !answered.value) {
    open.value = true;
    searchNow();
    return;
  }

  const option = results.value[active.value];
  if (option) add(option);
};

const browse = () => {
  open.value = false;
  emit("browse");
};

const onFocusout = (event: FocusEvent) => {
  const search = event.currentTarget as HTMLElement;

  if (!search.contains(event.relatedTarget as Node | null)) open.value = false;
};

const step = (by: 1 | -1) => {
  const count = results.value.length;

  for (let moved = 1; moved <= count; moved++) {
    const index = (active.value + by * moved + count * 2) % count;

    if (!isTaken(results.value[index])) {
      active.value = index;
      return;
    }
  }
};

const onKeydown = (event: KeyboardEvent) => {
  // An input method editor takes these keys while composing.
  if (event.isComposing) return;

  const typing = (event.target as HTMLElement).tagName === "INPUT";

  if (event.key === "Enter" && typing) {
    event.preventDefault();
    submit();
  } else if (event.key === "Escape") {
    open.value = false;
  } else if (showList.value && answered.value) {
    if (event.key === "ArrowDown") {
      event.preventDefault();
      step(1);
    } else if (event.key === "ArrowUp") {
      event.preventDefault();
      step(-1);
    }
  }
};
</script>

<template>
  <div
    class="cargo-grid-search"
    @keydown="onKeydown"
    @focusin="open = true"
    @focusout="onFocusout"
  >
    <FormInput
      :model-value="search"
      name="cargo-grid-ship-search"
      :label="t('labels.cargoGridViewer.searchShip')"
      :placeholder="t('labels.cargoGridViewer.searchShip')"
      :disabled="disabled"
      autocomplete="off"
      no-label
      inline
      standalone
      clearable
      @update:model-value="onInput"
    >
      <template #prefix>
        <i class="fa-light fa-magnifying-glass" />
      </template>
    </FormInput>

    <!-- A press on the list must not take the focus off the field, which would
         close the list before the click lands. -->
    <div
      v-if="showList"
      class="cargo-grid-search__popover"
      data-test="cargo-grid-search-results"
      @mousedown.prevent
    >
      <div
        v-if="failed && !isFetching"
        class="cargo-grid-search__state"
        aria-live="polite"
        data-test="cargo-grid-search-failed"
      >
        {{ t("home.landing.searchFailed") }}
      </div>
      <div
        v-else-if="!answered"
        class="cargo-grid-search__state"
        aria-live="polite"
        data-test="cargo-grid-search-searching"
      >
        <i class="fa-light fa-spinner-third fa-spin" aria-hidden="true" />
        {{ t("home.landing.searching") }}
      </div>
      <div
        v-else-if="!results.length"
        class="cargo-grid-search__state"
        aria-live="polite"
        data-test="cargo-grid-search-empty"
      >
        {{ t("home.landing.searchNoResults", { query: term }) }}
      </div>
      <ul
        v-else
        ref="list"
        class="cargo-grid-search__list"
        role="listbox"
        :aria-label="t('home.landing.searchResults')"
      >
        <li
          v-for="(option, index) in results"
          :key="option.id"
          role="option"
          class="cargo-grid-search__option"
          :class="{
            'cargo-grid-search__option--active': index === active,
            'cargo-grid-search__option--taken': isTaken(option),
          }"
          :aria-selected="index === active"
          :aria-disabled="isTaken(option)"
          :data-test="`cargo-grid-search-result-${option.slug}`"
          @mouseenter="!isTaken(option) && (active = index)"
          @click="add(option)"
        >
          <img
            v-if="option.media.storeImage?.smallUrl"
            :src="option.media.storeImage.smallUrl"
            class="cargo-grid-search__image"
            alt=""
          />
          <span v-else class="cargo-grid-search__image" />
          <span class="cargo-grid-search__text">
            <span class="cargo-grid-search__name">{{ option.name }}</span>
            <span class="cargo-grid-search__meta">
              {{
                isTaken(option)
                  ? t("modelPicker.badges.onCargoGrid")
                  : option.manufacturer.name
              }}
            </span>
          </span>
          <i
            v-if="!isTaken(option)"
            class="fa-light fa-plus"
            aria-hidden="true"
          />
        </li>
      </ul>
      <button
        v-if="answered && results.length && hasMore"
        type="button"
        class="cargo-grid-search__more"
        data-test="cargo-grid-search-more"
        @click="browse"
      >
        {{ t("home.landing.searchShowMore") }}
        <i class="fa-light fa-arrow-right" aria-hidden="true" />
      </button>
    </div>
  </div>
</template>

<style lang="scss" scoped>
@import "index";
</style>
