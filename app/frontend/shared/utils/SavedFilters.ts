import {
  parseQuery,
  stringifyQuery,
  type LocationQuery,
  type LocationQueryRaw,
} from "vue-router";

// A sort is not a filter, but a saved view without its order is half of it.
export const SAVED_SORT_KEYS = ["s", "sorts"];

// What a list's filter form takes: every key, and the ones it binds as a list.
// A prefix stands for the keys that name a record, like a ship's modules.
export interface ListFilterFields {
  keys: string[];
  listKeys: string[];
  keyPrefixes?: string[];
}

export const pickQuery = (
  query: LocationQuery,
  keys: string[],
): LocationQuery =>
  Object.fromEntries(
    Object.entries(query).filter(([key]) => keys.includes(key)),
  );

export const serializeSavedQuery = (query: LocationQueryRaw) =>
  stringifyQuery(query);

/*
 * A saved filter is the URL query a list once had, and lists change: a filter
 * renamed or removed since is a key the API now refuses outright, which reads
 * as the server being down. Only what the list still accepts is applied, and
 * the rest is counted so the reader learns why the set looks different.
 */
export const sanitizeSavedQuery = (
  saved: string,
  fields: ListFilterFields,
): { query: LocationQuery; dropped: number } => {
  const parsed = parseQuery(saved);
  const accepted = new Set([...fields.keys, ...SAVED_SORT_KEYS]);
  const lists = new Set(fields.listKeys);
  const query: LocationQuery = {};
  let dropped = 0;

  Object.entries(parsed).forEach(([key, value]) => {
    if (
      !accepted.has(key) &&
      !fields.keyPrefixes?.some((prefix) => key.startsWith(prefix))
    ) {
      dropped += 1;

      return;
    }

    // A one-item list comes back from the URL as a bare string, which a
    // multi-select cannot bind and the API drops.
    query[key] =
      (lists.has(key) || key.endsWith("In")) &&
      !Array.isArray(value) &&
      value !== null
        ? [value]
        : value;
  });

  return { query, dropped };
};

const comparable = (query: LocationQueryRaw) =>
  JSON.stringify(
    Object.keys(query)
      // The router keeps a key that was cleared, as undefined.
      .filter((key) => query[key] !== undefined)
      .sort()
      .map((key) => [key, [query[key]].flat().map(String).sort()]),
  );

export const sameSavedQuery = (a: LocationQueryRaw, b: LocationQueryRaw) =>
  comparable(a) === comparable(b);
