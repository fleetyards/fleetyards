import { defineStore } from "pinia";
import type { LocationQuery, RouteLocationNormalized } from "vue-router";
import { VIEW_STATE_KEYS } from "@/shared/composables/useFilters";
import { MODAL_QUERY_PARAM } from "@/shared/utils/ModalQuery";
import { withoutTrailingSlash } from "@/shared/utils/Paths";

type SavedFilter = {
  query: LocationQuery;
  // A list's own view keys only pick what it shows, so a link carrying nothing
  // else still gets the filter back.
  viewKeys: string[];
};

type FiltersState = {
  visibleFilters: string[];
  savedFilters: {
    [path: string]: SavedFilter;
  };
};

export const useFiltersStore = defineStore("filters", {
  state: (): FiltersState => ({
    visibleFilters: [],
    savedFilters: {},
  }),
  getters: {
    isVisible: (state) => {
      return (filterName: string) => state.visibleFilters.includes(filterName);
    },
  },
  actions: {
    toggle(filterName: string) {
      if (this.isVisible(filterName)) {
        this.hide(filterName);
      } else {
        this.show(filterName);
      }
    },
    show(filterName: string) {
      this.visibleFilters.push(filterName);
    },
    hide(filterName: string) {
      this.visibleFilters = this.visibleFilters.filter(
        (name) => name !== filterName,
      );
    },
    saveFilter(path: string, filter: SavedFilter) {
      this.savedFilters[withoutTrailingSlash(path)] = filter;
    },
    removeFilter(path: string) {
      delete this.savedFilters[withoutTrailingSlash(path)];
    },
    // A search typed into a hangar is the reader's, not the next person's on
    // this browser.
    clearSavedFilters() {
      this.savedFilters = {};
    },
  },
  persist: {
    pick: ["visibleFilters", "savedFilters"],
  },
});

// Keys that pick how a page is shown or what is open over it, never what it is
// filtered to.
export const isPassingKey = (key: string) =>
  VIEW_STATE_KEYS.includes(key) || key === MODAL_QUERY_PARAM;

/*
 * Arriving on a list with nothing but view state in the URL brings back the
 * filter and sort it was left with. A link that carries anything else -- a
 * filter, a sort, a page -- shows what it was shared with, and a navigation
 * within the list is left alone: clearing the filters is one, and must stay
 * cleared.
 */
export const restoreSavedFilter = (
  to: RouteLocationNormalized,
  from: RouteLocationNormalized,
) => {
  const key = withoutTrailingSlash(to.path);

  if (from.matched.length && withoutTrailingSlash(from.path) === key) return;

  const saved = useFiltersStore().savedFilters[key];

  if (!saved) return;

  const hasOwnKey = (query: LocationQuery) =>
    Object.keys(query).some(
      (queryKey) =>
        !isPassingKey(queryKey) && !saved.viewKeys.includes(queryKey),
    );

  // A key of its own in the restored query is what ends the redirect it
  // starts; without one it would redirect here again without end.
  if (hasOwnKey(to.query) || !hasOwnKey(saved.query)) return;

  return {
    path: to.path,
    hash: to.hash,
    query: { ...saved.query, ...to.query },
  };
};
