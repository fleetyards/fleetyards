import { useCargoContainers as useCargoContainersQuery } from "@/services/fyApi";
import {
  containerLooks,
  pickContainerLook,
} from "@/frontend/components/CargoGridViewer/containerLooks";

// What each container of a load looks like in the game.
export const useCargoContainers = (enabled: MaybeRefOrGetter<boolean>) => {
  const { data, isLoading } = useCargoContainersQuery({
    query: {
      enabled: computed(() => toValue(enabled)),
      staleTime: 60 * 60 * 1000,
    },
  });

  const looks = computed(() => containerLooks(data.value ?? []));

  const lookOf = (size: number, key: string, commodity?: string) =>
    pickContainerLook(looks.value, size, key, commodity);

  return { lookOf, loading: isLoading };
};
