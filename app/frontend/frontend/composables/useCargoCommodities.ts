import { useCommodities, type Commodity } from "@/services/fyApi";
import { cargoSizes } from "@/frontend/components/CargoGrids/cargoSets";

// The commodities a load names, and the containers each comes in.
export const useCargoCommodities = (
  slugs: MaybeRefOrGetter<(string | undefined)[]>,
) => {
  // Kept as the list changes, so picking one more does not unsettle the rest.
  const known = ref<Record<string, Commodity>>({});

  const unknown = computed(() =>
    [...new Set(toValue(slugs))]
      .filter((slug): slug is string => !!slug && !known.value[slug])
      .sort(),
  );

  const { data, isLoading } = useCommodities(
    computed(() => ({
      perPage: "96",
      q: { slugIn: unknown.value },
    })),
    { query: { enabled: computed(() => unknown.value.length > 0) } },
  );

  watch(
    data,
    (list) => {
      for (const commodity of list?.items ?? []) {
        known.value[commodity.slug] = commodity;
      }
    },
    { immediate: true },
  );

  const nameOf = (slug: string) => known.value[slug]?.name ?? slug;

  const sizesOf = (slug?: string) =>
    cargoSizes(slug ? known.value[slug]?.containerSizes : undefined);

  // A load cannot be split up before its containers are known. One that turns
  // out not to exist is loaded as any cargo.
  const waitingFor = (slug?: string) =>
    !!slug && isLoading.value && unknown.value.includes(slug);

  return { nameOf, sizesOf, waitingFor };
};
