<script lang="ts">
export default {
  name: "FilteredListSavedFilters",
};
</script>

<script lang="ts" setup>
import type { LocationQueryRaw, RouteLocationRaw } from "vue-router";
import Btn from "@/shared/components/base/Btn/index.vue";
import BtnDropdown from "@/shared/components/base/BtnDropdown/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { useComlink } from "@/shared/composables/useComlink";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { VIEW_STATE_KEYS } from "@/shared/composables/useFilters";
import { withoutTrailingSlash } from "@/shared/utils/Paths";
import {
  type ListFilterFields,
  sameSavedQuery,
  sanitizeSavedQuery,
  serializeSavedQuery,
} from "@/shared/utils/SavedFilters";
import { useSessionStore } from "@/frontend/stores/session";
import { type SavedFilter, useSavedFilters } from "@/services/fyApi";

interface Props {
  fields: ListFilterFields;
  // The list's own navigation: its filter form copies the URL only when it
  // mounts, and has to be remounted around the change or it writes its old
  // values straight back.
  navigate: (to: RouteLocationRaw) => Promise<void>;
  currentQuery: LocationQueryRaw;
  viewKeys?: string[];
}

const props = withDefaults(defineProps<Props>(), {
  viewKeys: () => [],
});

const { t } = useI18n();
const comlink = useComlink();
const { displayInfo } = useAppNotifications();
const route = useRoute();

const path = computed(() => withoutTrailingSlash(route.path) || "/");

// Only the frontend's filter forms report their keys, so this never mounts in
// the admin app, whose session store is a different one.
const sessionStore = useSessionStore();

const authenticated = computed(() => sessionStore.isAuthenticated);

const { data: savedFilters } = useSavedFilters(() => ({ path: path.value }), {
  query: { enabled: authenticated },
});

// Only what applying it would keep, so a set never greets its first use with
// filters it has lost.
const savableQuery = computed(
  () =>
    sanitizeSavedQuery(serializeSavedQuery(props.currentQuery), props.fields)
      .query,
);

const hasFilter = computed(() => Object.keys(savableQuery.value).length > 0);

const isActive = (savedFilter: SavedFilter) =>
  sameSavedQuery(
    sanitizeSavedQuery(savedFilter.query, props.fields).query,
    props.currentQuery,
  );

const apply = async (savedFilter: SavedFilter) => {
  const { query, dropped } = sanitizeSavedQuery(
    savedFilter.query,
    props.fields,
  );

  const viewState = Object.fromEntries(
    Object.entries(route.query).filter(([key]) =>
      [...VIEW_STATE_KEYS, ...props.viewKeys].includes(key),
    ),
  );

  await props.navigate({
    path: route.path,
    query: { ...query, ...viewState, perPage: route.query.perPage },
  });

  if (dropped) {
    displayInfo({
      text: t("filteredList.savedFilters.messages.dropped", {
        count: dropped,
      }),
    });
  }
};

const openSave = () => {
  comlink.emit("open-modal", {
    component: () =>
      import("@/shared/components/FilteredList/SavedFilters/NameModal/index.vue"),
    props: {
      path: path.value,
      query: serializeSavedQuery(savableQuery.value),
    },
  });
};

const openManage = () => {
  comlink.emit("open-modal", {
    component: () =>
      import("@/shared/components/FilteredList/SavedFilters/ManageModal/index.vue"),
    props: { path: path.value },
  });
};
</script>

<template>
  <BtnDropdown v-if="authenticated" data-test="saved-filters">
    <template #trigger="{ toggle, visible }">
      <Btn
        v-tooltip="t('filteredList.savedFilters.title')"
        :aria-label="t('filteredList.savedFilters.title')"
        :active="visible"
        aria-haspopup="menu"
        :aria-expanded="visible"
        data-test="saved-filters-toggle"
        @click="toggle"
      >
        <i
          :class="[
            savedFilters?.some(isActive) ? 'fa-solid' : 'fa-regular',
            'fa-bookmark',
          ]"
        />
      </Btn>
    </template>
    <Btn
      v-for="savedFilter in savedFilters"
      :key="savedFilter.id"
      :active="isActive(savedFilter)"
      :data-test="`saved-filter-${savedFilter.name}`"
      @click="apply(savedFilter)"
    >
      {{ savedFilter.name }}
    </Btn>
    <Btn
      :disabled="!hasFilter"
      data-test="saved-filters-save"
      @click="openSave"
    >
      <i class="fa-light fa-plus" />
      <span>{{ t("filteredList.savedFilters.save") }}</span>
    </Btn>
    <Btn
      v-if="savedFilters?.length"
      data-test="saved-filters-manage"
      @click="openManage"
    >
      <i class="fa-light fa-pen" />
      <span>{{ t("filteredList.savedFilters.manage") }}</span>
    </Btn>
  </BtnDropdown>
</template>
