import { type MaybeRefOrGetter } from "vue";
import {
  useFleetMembership as useFleetMembershipQuery,
  FeatureFlagName,
  FleetRoleResourceAccessEnum,
  type Fleet,
} from "@/services/fyApi";
import { useSessionStore } from "@/frontend/stores/session";
import { useFeatures } from "@/frontend/composables/useFeatures";
import { useFleetSubscription } from "@/frontend/composables/useFleetSubscription";

const EVENTS_ACCESS: FleetRoleResourceAccessEnum[] = [
  FleetRoleResourceAccessEnum.FLEET_MANAGE,
  FleetRoleResourceAccessEnum.FLEET_EVENTS_MANAGE,
  FleetRoleResourceAccessEnum.FLEET_EVENTS_READ,
];

const MISSIONS_ACCESS: FleetRoleResourceAccessEnum[] = [
  FleetRoleResourceAccessEnum.FLEET_MANAGE,
  FleetRoleResourceAccessEnum.FLEET_MISSIONS_MANAGE,
  FleetRoleResourceAccessEnum.FLEET_MISSIONS_READ,
];

// Missions are reached from the events page, but the events route only admits
// event access, so a role that reads missions and nothing else lands on
// NotAuthorized. It gets the same tab, pointed one page further in.
export const eventsRouteFor = (
  access: FleetRoleResourceAccessEnum[] | undefined,
): "fleet-events" | "fleet-missions" | undefined => {
  if (access?.some((resource) => EVENTS_ACCESS.includes(resource))) {
    return "fleet-events";
  }

  if (access?.some((resource) => MISSIONS_ACCESS.includes(resource))) {
    return "fleet-missions";
  }

  return undefined;
};

export const useFleetNavAccess = (
  fleet: MaybeRefOrGetter<
    | (Pick<Fleet, "features" | "publicFleet" | "squadronsEnabled"> &
        Partial<Pick<Fleet, "subscribed">> & {
          slug?: string;
          publicFleetStats?: boolean;
        })
    | undefined
  >,
) => {
  const route = useRoute();

  const sessionStore = useSessionStore();

  const { isFleetFeatureEnabled, isFleetSquadronsEnabled } = useFeatures();

  const { subscriptionRequired } = useFleetSubscription(fleet);

  // A premium tab asks what its API asks: is the capability rolled out here,
  // and has the fleet bought it. A tab that leads to the upsell is worse than
  // no tab; the upsell is still there for anyone arriving by URL.
  const premiumAvailable = (feature: FeatureFlagName) =>
    isFleetFeatureEnabled(toValue(fleet), feature) &&
    !subscriptionRequired.value;

  // The fleet's own slug first: an account page opened from a fleet keeps the
  // fleet in the navigation, but its route carries no slug.
  const fleetSlug = computed(
    () => toValue(fleet)?.slug ?? (route.params.slug as string | undefined),
  );

  const hasSlug = computed(() => !!fleetSlug.value);

  const { data: membership } = useFleetMembershipQuery(
    computed(() => fleetSlug.value ?? ""),
    {
      query: {
        retry: false,
        enabled: computed(() => hasSlug.value && sessionStore.isAuthenticated),
      },
    },
  );

  const hasResourceAccess = (...allowed: FleetRoleResourceAccessEnum[]) => {
    const access = membership.value?.fleetRole?.resourceAccess;

    if (!access) {
      return false;
    }

    return access.some((resource) => allowed.includes(resource));
  };

  const hasLogisticsAccess = computed(
    () => membership.value?.capabilities?.readInventories ?? false,
  );

  const hasShoppingListsAccess = computed(
    () => membership.value?.capabilities?.readShoppingLists ?? false,
  );

  const hasBlueprintsAccess = computed(
    () => membership.value?.capabilities?.readBlueprints ?? false,
  );

  const hasSquadronsAccess = computed(
    () => membership.value?.capabilities?.readSquadrons ?? false,
  );

  const hasContractsAccess = computed(() =>
    hasResourceAccess(
      FleetRoleResourceAccessEnum.FLEET_MANAGE,
      FleetRoleResourceAccessEnum.FLEET_CONTRACTS_MANAGE,
      FleetRoleResourceAccessEnum.FLEET_CONTRACTS_READ,
    ),
  );

  const eventsAccessRoute = computed(() =>
    eventsRouteFor(membership.value?.fleetRole?.resourceAccess),
  );

  const showLogisticsNav = computed(
    () =>
      !!membership.value &&
      hasLogisticsAccess.value &&
      premiumAvailable(FeatureFlagName.FLEET_LOGISTICS),
  );

  // No feature flag and no subscription: the fleet's list of what its members
  // can craft ships with the catalogue, free for every fleet, like the ships
  // tab. The privilege is the only gate.
  const showBlueprintsNav = computed(
    () => !!membership.value && hasBlueprintsAccess.value,
  );

  const showShoppingListsNav = computed(
    () => !!membership.value && hasShoppingListsAccess.value,
  );

  const showMembersNav = computed(() => !!membership.value);

  const showSettingsNav = computed(() => !!membership.value);

  const showStatsNav = computed(
    () => !!membership.value || !!toValue(fleet)?.publicFleetStats,
  );

  // The one tab somebody outside the fleet can reach, and the reason it stays
  // top-level rather than joining the Assets group.
  const showShipsNav = computed(
    () => !!membership.value || !!toValue(fleet)?.publicFleet,
  );

  const showSquadronsNav = computed(
    () =>
      !!membership.value &&
      hasSquadronsAccess.value &&
      isFleetSquadronsEnabled(toValue(fleet)),
  );

  // Where the fleet's ships are stationed is every member's to read; the
  // fleet's admins switch the feature on.
  const showTaskForcesNav = computed(
    () =>
      !!membership.value &&
      isFleetFeatureEnabled(toValue(fleet), FeatureFlagName.FLEET_TASK_FORCES),
  );

  // Every member reads the pages their rank opens; the list itself filters
  // out the rest.
  const showHandbookNav = computed(
    () =>
      !!membership.value &&
      isFleetFeatureEnabled(toValue(fleet), FeatureFlagName.FLEET_HANDBOOK),
  );

  const showContractsNav = computed(
    () =>
      !!membership.value &&
      hasContractsAccess.value &&
      premiumAvailable(FeatureFlagName.FLEET_CONTRACTS),
  );

  const showEventsNav = computed(
    () =>
      !!membership.value &&
      !!eventsAccessRoute.value &&
      premiumAvailable(FeatureFlagName.FLEET_MISSION_BUILDER),
  );

  const eventsNavRoute = computed(
    () => eventsAccessRoute.value ?? "fleet-missions",
  );

  const showToursNav = computed(
    () => !!membership.value && premiumAvailable(FeatureFlagName.FLEET_TOURS),
  );

  const toursNavActive = computed(() =>
    String(route.name ?? "").startsWith("fleet-tour"),
  );

  const logisticsNavActive = computed(() =>
    String(route.name ?? "").startsWith("fleet-logistics"),
  );

  const shoppingListsNavActive = computed(
    () => String(route.name ?? "") === "fleet-shopping-lists",
  );

  const blueprintsNavActive = computed(
    () => String(route.name ?? "") === "fleet-blueprints",
  );

  const shipsNavActive = computed(() =>
    ["fleet-ships", "fleet-fleetchart"].includes(String(route.name ?? "")),
  );

  const squadronsNavActive = computed(() =>
    String(route.name ?? "").startsWith("fleet-squadron"),
  );

  const taskForcesNavActive = computed(() =>
    String(route.name ?? "").startsWith("fleet-task-force"),
  );

  const handbookNavActive = computed(() =>
    String(route.name ?? "").startsWith("fleet-handbook"),
  );

  const contractsNavActive = computed(() =>
    String(route.name ?? "").startsWith("fleet-contract"),
  );

  // Missions and the calendar live under the events tab, and the mission
  // builder's own routes are nested deep enough that the name check alone
  // misses the ones reached by path.
  const eventsNavActive = computed(() => {
    const name = String(route.name ?? "");
    if (name.startsWith("fleet-event") || name.startsWith("fleet-mission")) {
      return true;
    }
    if (name === "fleet-calendar") return true;

    // Tours has no tab of its own -- it is reached from the events page, the
    // way missions already are -- so this is the tab that has to stay lit
    // while a reader is in there.
    if (name.startsWith("fleet-tour")) return true;

    const path = route.path || "";
    return /\/fleets\/[^/]+\/(events|missions|calendar|tours)/.test(path);
  });

  // A parent with nothing under it is a row that opens on an empty list, so
  // each group is present only when at least one of its children is. The
  // children keep the guards they already had -- grouping them changes where
  // they are, not who may see them.
  //
  // Ships is deliberately not in here. It is the one tab somebody outside the
  // fleet can reach, and a public surface behind a parent is a click added for
  // the reader least able to guess what the parent holds.
  const showAssetsNav = computed(
    () =>
      showBlueprintsNav.value ||
      showLogisticsNav.value ||
      showShoppingListsNav.value,
  );

  // The parent lights up on either of its children's routes, which is what
  // keeps the group findable once it is closed.
  const assetsNavActive = computed(
    () =>
      blueprintsNavActive.value ||
      logisticsNavActive.value ||
      shoppingListsNavActive.value,
  );

  return {
    membership,
    showMembersNav,
    showSettingsNav,
    showStatsNav,
    showAssetsNav,
    assetsNavActive,
    showShipsNav,
    shipsNavActive,
    showBlueprintsNav,
    blueprintsNavActive,
    showLogisticsNav,
    logisticsNavActive,
    showShoppingListsNav,
    shoppingListsNavActive,
    showSquadronsNav,
    squadronsNavActive,
    showTaskForcesNav,
    taskForcesNavActive,
    showHandbookNav,
    handbookNavActive,
    showContractsNav,
    showEventsNav,
    eventsNavRoute,
    showToursNav,
    toursNavActive,
    contractsNavActive,
    eventsNavActive,
  };
};
