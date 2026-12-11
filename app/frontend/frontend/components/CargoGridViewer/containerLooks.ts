import { equipmentItem, type CargoContainer } from "@/services/fyApi";

// One look a container can have, and where its model is.
export type ContainerLook = {
  id: string;
  url: () => Promise<string | undefined>;
  // What is drawn around it, in the same frame of reference.
  frameUrl?: string;
  // Not stretched to fill its box.
  keepsShape?: boolean;
};

export type ContainerLooks = Map<
  number,
  { byCommodity: Map<string, ContainerLook>; any: ContainerLook[] }
>;

// The containers players store their own things in, which the game sells as
// equipment. They stand in for the cargo containers of their size.
const STORAGE_SLUGS: Record<number, string> = {
  1: "stor-all-1-scu-self-storage-container",
  2: "stor-all-2-scu-self-storage-container",
  4: "stor-all-4-scu-self-storage-container",
  8: "stor-all-8-scu-self-storage-container",
};

const storageLook = (size: number): ContainerLook | undefined => {
  const slug = STORAGE_SLUGS[size];
  if (!slug) return undefined;

  return {
    id: slug,
    url: async () => (await equipmentItem(slug)).media?.holoTextured?.url,
  };
};

// How many looks of one size a load of nothing in particular is made up of, the
// commonest ones: each is a model to download.
const ANY_LOOKS = 3;

export const containerLooks = (containers: CargoContainer[]) => {
  const looks: ContainerLooks = new Map();

  const commonestFirst = [...containers].sort(
    (a, b) =>
      Number(b.default) - Number(a.default) ||
      b.commodities.length - a.commodities.length ||
      a.key.localeCompare(b.key),
  );

  for (const container of commonestFirst) {
    const look = {
      id: container.key,
      url: () => Promise.resolve(container.holoTextured.url),
    };
    const entry = looks.get(container.size) ?? {
      byCommodity: new Map<string, ContainerLook>(),
      any: [],
    };

    for (const slug of container.commodities) entry.byCommodity.set(slug, look);
    if (entry.any.length < ANY_LOOKS) entry.any.push(look);
    looks.set(container.size, entry);
  }

  return looks;
};

const hash = (text: string) => {
  let value = 7;
  for (let i = 0; i < text.length; i++) {
    value = (value * 31 + text.charCodeAt(i)) >>> 0;
  }

  return value;
};

// What a commodity is hauled in, or a look of its size for any other: always
// the same one for the same container.
export const pickContainerLook = (
  looks: ContainerLooks,
  size: number,
  key: string,
  commodity?: string,
): ContainerLook | undefined => {
  const entry = looks.get(size);
  if (!entry) return storageLook(size);

  if (commodity) return entry.byCommodity.get(commodity) ?? entry.any[0];

  return entry.any[hash(key) % entry.any.length];
};
