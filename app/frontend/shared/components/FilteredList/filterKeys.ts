import type { InjectionKey } from "vue";

// The query keys a list's filter form understands, which is what decides
// which parts of a saved filter still apply. A list whose form never reports
// them offers no saved filters, so an unknown filter is never sent.
export const listFilterKeysKey = Symbol("listFilterKeys") as InjectionKey<
  (keys: string[]) => void
>;

// Re-read on every change: a form that asks about other fields per view
// changes what it accepts without remounting.
export const useListFilterKeys = (fields: () => object) => {
  const register = inject(listFilterKeysKey, undefined);

  if (!register) return;

  watchEffect(() => register(Object.keys(fields())));
};
