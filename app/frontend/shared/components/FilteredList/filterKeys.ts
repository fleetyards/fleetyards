import type { InjectionKey } from "vue";
import type { ListFilterFields } from "@/shared/utils/SavedFilters";

// The query keys a list's filter form understands, which is what decides
// which parts of a saved filter still apply. A list whose form never reports
// them offers no saved filters, so an unknown filter is never sent.
export const listFilterKeysKey = Symbol("listFilterKeys") as InjectionKey<
  (fields: ListFilterFields) => void
>;

// Re-read on every change: a form that asks about other fields per view
// changes what it accepts without remounting. A field the form holds as a list
// has to come back as one, whatever its name.
export const useListFilterKeys = (fields: () => object) => {
  const register = inject(listFilterKeysKey, undefined);

  if (!register) return;

  watchEffect(() => {
    const entries = Object.entries(fields());

    register({
      keys: entries.map(([key]) => key),
      listKeys: entries
        .filter(([, value]) => Array.isArray(value))
        .map(([key]) => key),
    });
  });
};
