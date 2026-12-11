import { useQueries } from "@tanstack/vue-query";
import {
  component as fetchComponent,
  equipmentItem as fetchEquipment,
} from "@/services/fyApi";
import {
  CONTAINER_DEFS,
  type GridItem,
} from "@/frontend/components/CargoGridViewer/constants";
import {
  CargoItemKindsEnum,
  cargoItemKey,
  type CargoItem,
} from "@/frontend/components/CargoGrids/cargoSets";

const loadItem = async ({
  kind,
  slug,
}: CargoItem): Promise<GridItem | null> => {
  const id = cargoItemKey({ kind, slug });

  if (kind === CargoItemKindsEnum.COMPONENT) {
    const { name, gridCells, gridFrame, media } = await fetchComponent(slug);

    return gridCells
      ? {
          id,
          name,
          cells: gridCells,
          modelUrl: media.holoTextured?.url,
          frameUrl: gridFrame?.url,
        }
      : null;
  }

  const { name, volume, media } = await fetchEquipment(slug);
  const cells = CONTAINER_DEFS.find(({ size }) => size === volume);

  return cells
    ? {
        id,
        name,
        cells: { x: cells.x, y: cells.y, z: cells.z },
        modelUrl: media?.holoTextured?.url,
      }
    : null;
};

// The things a load names that stand on the grid as they are.
export const useCargoItems = (
  items: MaybeRefOrGetter<(CargoItem | undefined)[]>,
) => {
  const wanted = computed(() => [
    ...new Map(
      toValue(items)
        .filter((item): item is CargoItem => !!item)
        .map((item) => [cargoItemKey(item), item]),
    ).values(),
  ]);

  const queries = useQueries({
    queries: computed(() =>
      wanted.value.map((item) => ({
        queryKey: ["cargo-item", item.kind, item.slug],
        queryFn: () => loadItem(item),
        staleTime: 60 * 60 * 1000,
      })),
    ),
  });

  const stateOf = (item?: CargoItem) => {
    if (!item) return undefined;

    const key = cargoItemKey(item);

    return queries.value[
      wanted.value.findIndex((other) => cargoItemKey(other) === key)
    ];
  };

  const itemOf = (item?: CargoItem) => stateOf(item)?.data ?? undefined;

  const waitingForItem = (item?: CargoItem) =>
    !!item && (stateOf(item)?.isPending ?? true);

  return { itemOf, waitingForItem };
};
