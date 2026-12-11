import type { LocationQuery } from "vue-router";
import { useFiltersStore } from "@/shared/stores/filters";

/*
 * Remembers what a page was left with, for the router to bring back when it is
 * next opened bare. An empty query forgets it; `undefined` leaves what was
 * remembered before as it is.
 */
export const useSavedQuery = (
  query: () => LocationQuery | undefined,
  viewKeys: () => string[] = () => [],
) => {
  const route = useRoute();

  const filtersStore = useFiltersStore();

  // The route moves on before the page unmounts, and what it reads then is the
  // next page's query, not this one's. The record, not the path: `/ships` and
  // `/ships/` are one list, and so is the same list for another fleet.
  const record = route.matched[route.matched.length - 1];

  const save = () => {
    if (route.matched[route.matched.length - 1] !== record) return;

    const current = query();

    if (!current) return;

    // The router keeps a key that was cleared, as undefined.
    const set = Object.fromEntries(
      Object.entries(current).filter(([, value]) => value != null),
    );

    if (!Object.keys(set).length) {
      filtersStore.removeFilter(route.path);

      return;
    }

    filtersStore.saveFilter(route.path, {
      query: set,
      viewKeys: viewKeys(),
    });
  };

  watch(query, save);

  onMounted(save);
};
