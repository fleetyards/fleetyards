import type { RouteLocationNormalized, Router } from "vue-router";
import { FeatureFlagName, type Model } from "@/services/fyApi";
import { featuresQueryOptions } from "@/frontend/composables/useFeatures";
import { ensureQueryData } from "@/frontend/utils/RouteGuards/queryData";
import { prefersReducedMotion } from "@/shared/components/HoloViewer/reveal";

export const SHIP_PICTURE = "ship-picture";
export const SHIP_NAME = "ship-name";

type ShipArrival = { model: Model; picture: string };

// The card a ship is being opened from.
let departure: (ShipArrival & { card: HTMLElement }) | undefined;

// The ship being opened, as its card knew it, to show until its page has
// loaded.
const arrival = shallowRef<ShipArrival>();

// Whether the card is still on its way: what it lands on has to stay put.
const travelling = ref(false);

export const useShipArrival = () => ({
  arrival: shallowReadonly(arrival),
  travelling: readonly(travelling),
});

export const departFrom = (
  card: HTMLElement,
  ship: ShipArrival,
  event: MouseEvent,
) => {
  if (
    event.button ||
    event.metaKey ||
    event.ctrlKey ||
    event.shiftKey ||
    event.altKey
  ) {
    return;
  }

  departure = { ...ship, card };
};

export const endArrival = (slug: string) => {
  if (arrival.value?.model.slug === slug) arrival.value = undefined;
};

const nameParts = (root: HTMLElement) => {
  const named = [SHIP_PICTURE, SHIP_NAME].flatMap((name) => {
    const part = root.querySelector<HTMLElement>(`[data-arrival="${name}"]`);

    return part ? [{ part, name }] : [];
  });

  named.forEach(({ part, name }) => {
    part.style.viewTransitionName = name;
  });

  return () =>
    named.forEach(({ part }) => {
      part.style.viewTransitionName = "";
    });
};

const redesigned = async () => {
  try {
    const features = await ensureQueryData(featuresQueryOptions());

    return features.includes(FeatureFlagName.SHIP_DETAIL_REDESIGN);
  } catch {
    return false;
  }
};

// Opens a ship's page out of the card that was clicked: its picture grows into
// the stage, its name into the headline.
export const installShipArrival = (router: Router) => {
  // Navigations overlap where another starts before one is through, so each
  // only ever settles what is its own.
  const landings = new Map<
    RouteLocationNormalized,
    (opened: boolean) => void
  >();
  let arrivingAt: RouteLocationNormalized | undefined;
  let current: ViewTransition | undefined;

  const abandon = (to: RouteLocationNormalized) => {
    if (arrivingAt === to) arrival.value = undefined;

    landings.get(to)?.(false);
    landings.delete(to);
  };

  router.beforeResolve(async (to) => {
    const from = departure;
    departure = undefined;

    if (
      !from ||
      to.name !== "ship" ||
      to.params.slug !== from.model.slug ||
      !(await redesigned())
    ) {
      return;
    }

    arrivingAt = to;
    arrival.value = { model: from.model, picture: from.picture };

    if (
      !document.startViewTransition ||
      prefersReducedMotion() ||
      !from.card.isConnected
    ) {
      return;
    }

    const unnameCard = nameParts(from.card);
    let unnamePage: (() => void) | undefined;

    travelling.value = true;

    // The page may only change once the browser has its picture of this one.
    await new Promise<void>((leave) => {
      const transition = document.startViewTransition(async () => {
        const landed = new Promise<boolean>((resolve) => {
          landings.set(to, resolve);
        });
        leave();
        const opened = await landed;

        unnameCard();
        if (!opened) return;

        // Smooth scrolling would carry the page on under its picture.
        if (!to.hash) window.scrollTo({ top: 0, left: 0, behavior: "instant" });

        const page = document.querySelector<HTMLElement>(".ship-detail");
        if (page) unnamePage = nameParts(page);
      });

      current = transition;

      // Skipped, in a hidden tab or by another one: the page opened all the
      // same.
      transition.ready.catch(() => undefined);

      const done = () => {
        unnameCard();
        unnamePage?.();
        if (current === transition) travelling.value = false;
      };
      transition.finished.then(done, done);
    });
  });

  router.afterEach(async (to, _from, failure) => {
    if (failure) {
      abandon(to);
      return;
    }

    departure = undefined;
    if (to.name !== "ship") arrival.value = undefined;

    const land = landings.get(to);
    landings.delete(to);
    if (!land) return;

    // Drawn, and scrolled to its top.
    await nextTick();
    setTimeout(() => land(true));
  });

  router.onError((_error, to) => abandon(to));
};
