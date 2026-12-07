import {
  parseQuery,
  stringifyQuery,
  type LocationQuery,
  type LocationQueryRaw,
} from "vue-router";

// A sort is not a filter, but a saved view without its order is half of it.
export const SAVED_SORT_KEYS = ["s", "sorts"];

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
  acceptedKeys: string[],
): { query: LocationQuery; dropped: number } => {
  const parsed = parseQuery(saved);
  const accepted = new Set([...acceptedKeys, ...SAVED_SORT_KEYS]);
  const query: LocationQuery = {};
  let dropped = 0;

  Object.entries(parsed).forEach(([key, value]) => {
    if (!accepted.has(key)) {
      dropped += 1;

      return;
    }

    // A one-item list comes back from the URL as a bare string, which a
    // multi-select cannot bind and the API drops.
    query[key] =
      key.endsWith("In") && !Array.isArray(value) && value !== null
        ? [value]
        : value;
  });

  return { query, dropped };
};

const comparable = (query: LocationQueryRaw) =>
  JSON.stringify(
    Object.keys(query)
      .sort()
      .map((key) => [key, [query[key]].flat().map(String).sort()]),
  );

export const sameSavedQuery = (a: LocationQueryRaw, b: LocationQueryRaw) =>
  comparable(a) === comparable(b);
