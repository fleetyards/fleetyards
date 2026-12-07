<script lang="ts">
export default {
  name: "AppNavigationFleetNav",
};
</script>

<script lang="ts" setup>
import { SHIP_GLYPH } from "@/shared/glyphs/ships";
import NavItem from "@/shared/components/AppNavigation/NavItem/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { useComlink } from "@/shared/composables/useComlink";
import {
  useFleet as useFleetQuery,
  usePublicFleet as usePublicFleetQuery,
} from "@/services/fyApi";
import { useSessionStore } from "@/frontend/stores/session";
import { useFleetNavAccess } from "@/frontend/composables/useFleetNavAccess";
import { useMobile } from "@/shared/composables/useMobile";
import { FeatureFlagName } from "@/services/fyApi";

const { t } = useI18n();

const route = useRoute();

const sessionStore = useSessionStore();

type Props = {
  // Not always the route's: an account page keeps the fleet it was opened from.
  slug: string;
};

const props = defineProps<Props>();

const fleetSlug = computed(() => props.slug);

const hasSlug = computed(() => !!props.slug);

const { data: fleet, refetch } = useFleetQuery(fleetSlug, {
  query: {
    retry: false,
    enabled: computed(() => hasSlug.value && sessionStore.isAuthenticated),
  },
});

const { data: publicFleet } = usePublicFleetQuery(fleetSlug, {
  query: {
    retry: false,
    enabled: computed(
      () => hasSlug.value && (!sessionStore.isAuthenticated || !fleet.value),
    ),
  },
});

const currentFleet = computed(() => {
  return fleet.value || publicFleet.value;
});

const {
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
  contractsNavActive,
  eventsNavActive,
} = useFleetNavAccess(currentFleet);

// The tab keeps its place in the order but says where it goes: a role that
// reads missions and not events is sent to the missions list.
const eventsNavLabel = computed(() =>
  eventsNavRoute.value === "fleet-missions"
    ? t("nav.fleets.missions.index")
    : t("nav.fleets.events.index"),
);

const mobile = useMobile();

// Tour targets on desktop only. On a phone this navigation is the slide-out
// menu, which stays laid out off-screen while closed -- a tour would spotlight
// it there instead of the bottom bar, which carries its own targets.
const tourTarget = (id: string) => (mobile.value ? undefined : id);

const comlink = useComlink();

onMounted(() => {
  comlink.on("fleet-update", refetch);
});
</script>

<template>
  <!-- A signed-in reader leaves through the switcher; a guest has none. -->
  <NavItem
    v-if="!sessionStore.isAuthenticated"
    :to="{ name: 'home' }"
    :label="t('nav.back')"
    icon="fa-light fa-chevron-left"
  />
  <template v-if="currentFleet">
    <!-- The switcher above already names the fleet. -->
    <NavItem
      :to="{ name: 'fleet', params: { slug: currentFleet.slug } }"
      :label="t('nav.fleets.overview')"
      icon="fa-duotone fa-home-alt"
      :active="route.name === 'fleet'"
    />
    <!-- Top-level, and staying there: this is the one tab somebody outside
         the fleet can reach, and a public surface behind a parent is a click
         added for the reader least able to guess what the parent holds. -->
    <NavItem
      v-if="showShipsNav"
      :to="{ name: 'fleet-ships', params: { slug: currentFleet.slug } }"
      :label="t('nav.fleets.ships')"
      :active="shipsNavActive"
      :icon="SHIP_GLYPH"
    />

    <NavItem
      v-if="showMembersNav"
      :to="{ name: 'fleet-members', params: { slug: currentFleet.slug } }"
      :label="t('nav.fleets.members.index')"
      :active="String(route.name).startsWith('fleet-members')"
      icon="fa-duotone fa-users"
    />

    <!-- Next to Members rather than in a group of its own: a squadron is
         the roster sub-divided, and somebody looking for one looks where
         the people are. -->
    <NavItem
      v-if="showSquadronsNav"
      :to="{ name: 'fleet-squadrons', params: { slug: currentFleet.slug } }"
      :label="t('nav.fleets.squadrons.index')"
      :active="squadronsNavActive"
      icon="fa-duotone fa-shield-halved"
    />

    <!-- After Squadrons, which divide the people: a Task Force divides the
         ships. -->
    <NavItem
      v-if="showTaskForcesNav"
      :to="{ name: 'fleet-task-forces', params: { slug: currentFleet.slug } }"
      :label="t('taskForces.nav')"
      :feature="FeatureFlagName.FLEET_TASK_FORCES"
      :active="taskForcesNavActive"
      icon="fa-duotone fa-flag-swallowtail"
    />

    <NavItem
      v-if="showHandbookNav"
      :to="{ name: 'fleet-handbook', params: { slug: currentFleet.slug } }"
      :label="t('fleetHandbook.nav')"
      :feature="FeatureFlagName.FLEET_HANDBOOK"
      :active="handbookNavActive"
      icon="fa-duotone fa-book"
    />

    <!-- What the fleet holds between its members: the recipes they can make
         and the stock they have put in. -->
    <NavItem
      v-if="showAssetsNav"
      :label="t('nav.fleets.assets')"
      menu-key="fleet-assets-menu"
      :submenu-active="assetsNavActive"
      icon="fa-duotone fa-layer-group"
    >
      <template #submenu>
        <NavItem
          v-if="showBlueprintsNav"
          :to="{
            name: 'fleet-blueprints',
            params: { slug: currentFleet.slug },
          }"
          :label="t('nav.fleets.blueprints')"
          :active="blueprintsNavActive"
          icon="fa-duotone fa-notes"
        />
        <NavItem
          v-if="showLogisticsNav"
          :to="{
            name: 'fleet-logistics',
            params: { slug: currentFleet.slug },
          }"
          :label="t('nav.fleets.logistics.index')"
          :feature="FeatureFlagName.FLEET_LOGISTICS"
          :active="logisticsNavActive"
          icon="fa-duotone fa-boxes-stacked"
        />
        <NavItem
          v-if="showShoppingListsNav"
          :to="{
            name: 'fleet-shopping-lists',
            params: { slug: currentFleet.slug },
          }"
          :label="t('nav.fleets.shoppingLists')"
          :active="shoppingListsNavActive"
          icon="fa-duotone fa-cart-shopping"
        />
      </template>
    </NavItem>

    <NavItem
      v-if="showContractsNav"
      :data-tour="tourTarget('fleet-contracts')"
      :to="{
        name: 'fleet-contracts',
        params: { slug: currentFleet.slug },
      }"
      :label="t('nav.fleets.contracts.index')"
      :feature="FeatureFlagName.FLEET_CONTRACTS"
      :active="contractsNavActive"
      icon="fa-duotone fa-clipboard-list"
    />

    <!-- Tours has no row of its own: it is reached from the events page, the
         way missions already are, and this tab stays lit while a reader is
         in there. -->
    <NavItem
      v-if="showEventsNav"
      :data-tour="tourTarget('fleet-events')"
      :to="{
        name: eventsNavRoute,
        params: { slug: currentFleet.slug },
      }"
      :label="eventsNavLabel"
      :feature="FeatureFlagName.FLEET_MISSION_BUILDER"
      :active="eventsNavActive"
      icon="fa-duotone fa-calendar-day"
    />

    <NavItem
      v-if="showStatsNav"
      :to="{ name: 'fleet-stats', params: { slug: currentFleet.slug } }"
      :label="t('nav.fleets.stats')"
      :active="route.name === 'fleet-stats'"
      icon="fa-duotone fa-chart-bar"
    />
    <NavItem
      v-if="showSettingsNav"
      :to="{ name: 'fleet-settings', params: { slug: currentFleet.slug } }"
      :label="t('nav.fleets.settings.index')"
      :active="String(route.name).startsWith('fleet-settings')"
      icon="fa-duotone fa-cogs"
    />
  </template>
</template>
