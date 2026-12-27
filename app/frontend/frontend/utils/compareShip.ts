import type { RouteLocationRaw } from "vue-router";

// One column of a ship comparison as the URL names it: a ship as it comes, or a
// ship under one of its loadouts, as `slug:loadoutId`. A slug has no colon, so
// a link from before loadouts could be compared reads as it always did.
export type CompareShipEntry = {
  slug: string;
  loadoutId?: string;
};

export const parseCompareShip = (key: string): CompareShipEntry => {
  const [slug, loadoutId] = key.split(":");

  return { slug, loadoutId: loadoutId || undefined };
};

export const compareShipKey = (slug: string, loadoutId?: string) =>
  loadoutId ? `${slug}:${loadoutId}` : slug;

// The ship as it comes beside the given loadouts of it.
export const compareLoadoutsRoute = (
  slug: string,
  loadoutIds: string[],
): RouteLocationRaw => ({
  name: "compare",
  query: {
    models: [slug, ...loadoutIds.map((id) => compareShipKey(slug, id))],
  },
});
