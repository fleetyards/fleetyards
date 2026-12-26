import { type ListedLoadoutQuery } from "@/services/fyApi";
import { useFilters } from "@/shared/composables/useFilters";

export const useListedLoadoutFilters = (
  updateCallback?: (() => void) | (() => Promise<void>),
) => useFilters<ListedLoadoutQuery>({ updateCallback });
