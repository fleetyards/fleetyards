import { storeToRefs } from "pinia";
import { useHangarStarmap, useLocationPeopleAnywhere } from "@/services/fyApi";
import { useSessionStore } from "@/frontend/stores/session";
import { marksByPlace } from "@/frontend/components/Starmap/hangar";

// The same list the starmap asks for, so the two share one request.
const PEOPLE_LIMIT = 200;

/**
 * The reader's ships, their last flight and the friends and fleet mates they
 * can see, counted on every place and the places it lies in.
 */
export const usePlaceMarks = () => {
  const { isAuthenticated } = storeToRefs(useSessionStore());

  const { data: hangar } = useHangarStarmap({
    query: { enabled: isAuthenticated },
  });

  const { data: people } = useLocationPeopleAnywhere(
    computed(() => ({ limit: PEOPLE_LIMIT, fleetSlug: undefined })),
    { query: { enabled: isAuthenticated } },
  );

  // Gated as well: a disabled query still serves its cache after sign-out.
  const marks = computed(() =>
    isAuthenticated.value
      ? marksByPlace(hangar.value, people.value?.people)
      : new Map(),
  );

  return { marks };
};
