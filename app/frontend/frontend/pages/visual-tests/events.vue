<script lang="ts">
export default {
  name: "VisualTestsEventsPage",
};
</script>

<script lang="ts" setup>
import Heading from "@/shared/components/base/Heading/index.vue";
import { HeadingLevelEnum } from "@/shared/components/base/Heading/types";
import EventPanel from "@/frontend/components/Fleets/Events/EventPanel/index.vue";
import EventSignupCta from "@/frontend/components/Fleets/Events/EventSignupCta/index.vue";
import EventSlotRow from "@/frontend/components/Fleets/Events/EventSlotRow/index.vue";
import EventShipCard from "@/frontend/components/Fleets/Events/EventShipCard/index.vue";
import CalendarGrid from "@/frontend/components/Fleets/Events/CalendarGrid/index.vue";
import EventTeamCard from "@/frontend/components/Fleets/Events/EventTeamCard/index.vue";
import MissionPanel from "@/frontend/components/Fleets/Missions/MissionPanel/index.vue";
import YourSignupPanel from "@/frontend/components/Fleets/Events/YourSignupPanel/index.vue";
import UnassignedSignups from "@/frontend/components/Fleets/Events/UnassignedSignups/index.vue";
import {
  type Fleet,
  type FleetEvent,
  type FleetEventExtended,
  type FleetEventShip,
  type FleetEventSignup,
  type FleetEventSlot,
  type FleetEventTeam,
  type Mission,
  FleetEventDiscordPingEnum,
  FleetEventSignupApprovalEnum,
  FleetEventSignupStatusEnum,
  FleetEventSlottableTypeEnum,
  FleetEventStatusEnum,
  FleetEventVisibilityEnum,
  MissionCategoryEnum,
  VehicleLoadoutKindEnum,
  useModel as useModelQuery,
} from "@/services/fyApi";

/*
 * Fixtures rather than fetched records: this page exists to pin how the
 * surfaces render, and a seeded fleet would make every state depend on the
 * backend agreeing to produce it. The statuses in particular are the point -
 * six lifecycle tones is not something a scenario hands you for free.
 */
const NOW = "2026-09-04T19:30:00Z";

const fleet: Fleet = {
  features: [],
  subscribed: false,
  id: "fleet-1",
  fid: "SILENTWINGS",
  name: "Silent Wings",
  slug: "silent-wings",
  publicFleet: true,
  publicFleetStats: true,
  publicAwards: false,
  alliesFleet: false,
  alliesFleetStats: false,
  alliesFleetMembers: false,
  squadronsEnabled: false,
  personalContractsEnabled: true,
  listedInDirectory: false,
  createdAt: NOW,
  updatedAt: NOW,
};

const eventFor = (
  status: FleetEventStatusEnum,
  overrides: Partial<FleetEvent> = {},
): FleetEvent => ({
  id: `event-${status}`,
  fleetId: fleet.id,
  title: "Jumptown Convoy Escort",
  slug: `jumptown-${status}`,
  description:
    "Two Connies riding shotgun on a laden Hull-C out of Levski. Comms discipline expected.",
  status,
  startsAt: NOW,
  timezone: "UTC",
  location: "Levski, Delamar",
  meetupLocation: "Port Olisar, Pad 7",
  visibility: FleetEventVisibilityEnum.FLEET,
  category: MissionCategoryEnum.CARGO_HAULING,
  autoLockEnabled: true,
  taskForceOwnersAttend: true,
  signupApproval: FleetEventSignupApprovalEnum.DIRECT,
  archived: false,
  externalUid: "uid-1",
  signupsCount: 14,
  teamCount: 2,
  past: false,
  signupsOpen: true,
  discordConfigured: false,
  discordPublishPing: FleetEventDiscordPingEnum.FLEET,
  discordReminderPing: FleetEventDiscordPingEnum.FLEET,
  recurring: true,
  createdAt: NOW,
  updatedAt: NOW,
  ...overrides,
});

// Every lifecycle state, which the panel's end-cap now carries.
const lifecycle: Array<{ status: FleetEventStatusEnum; past?: boolean }> = [
  { status: FleetEventStatusEnum.DRAFT },
  { status: FleetEventStatusEnum.OPEN },
  { status: FleetEventStatusEnum.LOCKED },
  { status: FleetEventStatusEnum.ACTIVE },
  { status: FleetEventStatusEnum.COMPLETED },
  { status: FleetEventStatusEnum.CANCELLED },
  // A past event still sitting in `open` reads as past, not as open signups.
  { status: FleetEventStatusEnum.OPEN, past: true },
];

const signup = (
  username: string,
  status: FleetEventSignupStatusEnum,
  overrides: Partial<FleetEventSignup> = {},
): FleetEventSignup => ({
  id: `signup-${username}`,
  fleetEventId: "event-open",
  status,
  user: { id: `user-${username}`, username },
  ...overrides,
});

const slot = (
  title: string,
  overrides: Partial<FleetEventSlot> = {},
): FleetEventSlot => ({
  id: `slot-${title}`,
  slottableType: FleetEventSlottableTypeEnum.FLEET_EVENT_SHIP,
  slottableId: "ship-1",
  title,
  position: 0,
  derived: false,
  effectiveSignupApproval: FleetEventSignupApprovalEnum.DIRECT,
  signups: [],
  ...overrides,
});

const openEvent = eventFor(FleetEventStatusEnum.OPEN);

// The four row states: free, taken by someone else, taken by you, and a
// tentative signup whose ship does not match the slot.
const slots: FleetEventSlot[] = [
  slot("Pilot", { positionType: "Command" }),
  slot("Co-pilot / Scanner", {
    positionType: "Support",
    signups: [signup("ThalosVex", FleetEventSignupStatusEnum.CONFIRMED)],
  }),
  slot("Turret — dorsal", {
    positionType: "Gunner",
    signups: [signup("Marrow_K", FleetEventSignupStatusEnum.TENTATIVE)],
  }),
  slot("Engineering", {
    positionType: "Support",
    description:
      "Bring repair components; expect hull damage on the return leg.",
  }),
];

const ship = (overrides: Partial<FleetEventShip> = {}): FleetEventShip => ({
  id: "ship-1",
  fleetEventTeamId: "team-1",
  position: 0,
  strict: false,
  slots,
  title: "Escort — Constellation",
  description: "Shields up, stay on the Hull-C's port side.",
  filters: { classification: "Combat", minCrew: 3, minCargo: 96 },
  allowedModels: [],
  ...overrides,
});

/*
 * A ship pinned to one model rather than described by filters. The model is
 * fetched rather than written out here, the way the metrics and panels pages do
 * it: a hand-made image URL goes stale, and the point of this card is how a real
 * cover and a real crew count render.
 */
const SHIP_SLUG = "rsi-constellation-mk-iv-andromeda";

const { data: shipModel } = useModelQuery(SHIP_SLUG);

/*
 * The ship payload carries its own trimmed model, whose `image` the API picks
 * from store_image, then angled_view, then the fleetchart — the full Model this
 * query returns keeps its pictures under `media` instead, so handing it over
 * whole leaves the card with no cover. Same order as the jbuilder.
 */
const dedicatedShip = computed<FleetEventShip>(() =>
  ship({
    id: "ship-3",
    title: "Wing lead",
    description: "Flies point, calls the merge.",
    filters: undefined,
    model: shipModel.value && {
      id: shipModel.value.id,
      name: shipModel.value.name,
      slug: shipModel.value.slug,
      crew: shipModel.value.crew?.value,
      image:
        shipModel.value.media?.storeImage ?? shipModel.value.media?.angledView,
    },
  } as Partial<FleetEventShip>),
);

/*
 * The calendar reads startsAt, so its fixtures sit in the month being shown
 * rather than on the fixed date the cards use — otherwise the grid opens on the
 * current month and renders empty.
 */
// A fixed evening slot on days around today: the week view only draws
// 08:00–24:00, so a fixture at the current clock time can fall outside it.
const at = (dayOffset: number) => {
  const d = new Date();
  d.setDate(d.getDate() + dayOffset);
  d.setHours(19, 30, 0, 0);

  return d.toISOString();
};

const forTwoHours = (iso: string) =>
  new Date(new Date(iso).getTime() + 2 * 60 * 60 * 1000).toISOString();

const calendarEvents: FleetEvent[] = [
  eventFor(FleetEventStatusEnum.OPEN, {
    id: "cal-1",
    slug: "cal-open",
    title: "Convoy escort",
    startsAt: at(2),
    endsAt: forTwoHours(at(2)),
  }),
  eventFor(FleetEventStatusEnum.LOCKED, {
    id: "cal-2",
    slug: "cal-locked",
    title: "Salvage sweep",
    category: MissionCategoryEnum.SALVAGE,
    startsAt: at(5),
    endsAt: forTwoHours(at(5)),
  }),
  eventFor(FleetEventStatusEnum.ACTIVE, {
    id: "cal-3",
    slug: "cal-live",
    title: "Mining run",
    category: MissionCategoryEnum.MINING,
    startsAt: at(-3),
    endsAt: forTwoHours(at(-3)),
  }),
];

const team: FleetEventTeam = {
  id: "team-1",
  fleetEventId: openEvent.id,
  title: "Escort Wing",
  position: 0,
  slots: [],
  ships: [ship()],
};

// The team as the detail page renders it: its own slots, and a ship holding
// more of them.
// The third kind of spot: no filters, a hand-picked list of ships that fit.
const listedShip = ship({
  id: "ship-4",
  title: "Escort — either will do",
  description: "Whatever is on the pad.",
  filters: undefined,
  allowedModels: [
    { id: "model-a", name: "Constellation Andromeda", slug: "connie" },
    { id: "model-b", name: "Freelancer MAX", slug: "freelancer-max" },
  ],
});

/*
 * A spot that names no model, flown in the ship its pilot brought: the card
 * takes that ship's cover and name, and its shared loadout opens from the marker.
 */
const broughtShip = computed<FleetEventShip>(() =>
  ship({
    id: "ship-5",
    title: undefined,
    description: undefined,
    slots: [
      slot("Pilot", {
        positionType: "Command",
        signups: [
          signup("ThalosVex", FleetEventSignupStatusEnum.CONFIRMED, {
            vehicle: shipModel.value && {
              id: "vehicle-1",
              name: "Wandering Star",
              model: {
                id: shipModel.value.id,
                name: shipModel.value.name,
                slug: shipModel.value.slug,
                image:
                  shipModel.value.media?.storeImage ??
                  shipModel.value.media?.angledView,
              },
              activeLoadout: {
                id: "loadout-1",
                name: "Bounty run",
                modelId: "model-1",
                active: true,
                public: true,
                system: false,
                kind: VehicleLoadoutKindEnum.FLEETYARDS,
                items: [],
                powerPresets: [],
                createdAt: NOW,
                updatedAt: NOW,
              },
            },
          }),
        ],
      }),
      slot("Turret — dorsal", { positionType: "Gunner" }),
    ],
  }),
);

const populatedTeam = computed<FleetEventTeam>(() => ({
  ...team,
  description: "Two Connies on the Hull-C's flanks, one scanning ahead.",
  slots: slots.slice(0, 2),
  ships: [dedicatedShip.value],
}));

const mission: Mission = {
  id: "mission-1",
  title: "Standing Jumptown Run",
  slug: "standing-jumptown-run",
  category: MissionCategoryEnum.CARGO_HAULING,
  archived: false,
  teamCount: 2,
  shipCount: 5,
  description: "The reusable template the weekly escort is spawned from.",
  createdAt: NOW,
  updatedAt: NOW,
};

const archivedMission: Mission = {
  ...mission,
  id: "mission-2",
  slug: "retired-run",
  title: "Retired Run",
  archived: true,
};

const CURRENT_USER = "user-ThalosVex";

// Every signup status, since the badge colours only the two that commit.
const ownSignups = Object.values(FleetEventSignupStatusEnum).map((status) =>
  signup("ThalosVex", status, {
    id: `own-${status}`,
    notes:
      status === FleetEventSignupStatusEnum.CONFIRMED
        ? "Bringing my own medgun."
        : undefined,
  }),
);

const unassigned = [
  signup("Kaelith", FleetEventSignupStatusEnum.CONFIRMED),
  signup("Marrow", FleetEventSignupStatusEnum.TENTATIVE),
  signup("Oskari", FleetEventSignupStatusEnum.INTERESTED),
];
</script>

<template>
  <Heading :level="HeadingLevelEnum.H2">Event card, by lifecycle</Heading>
  <p>
    The tone is on the panel's end-cap — the frame stays neutral. The chip
    beside the title names it, so the state is never carried by colour alone.
    The last card is a past event still sitting in <code>open</code>.
  </p>
  <div class="row">
    <div
      v-for="entry in lifecycle"
      :key="`${entry.status}-${entry.past}`"
      class="col-12 col-md-6 col-lg-4"
    >
      <EventPanel
        :fleet="fleet"
        :event="eventFor(entry.status, { past: entry.past })"
        can-manage
      />
    </div>
  </div>

  <Heading :level="HeadingLevelEnum.H2">Mission card</Heading>
  <div class="row">
    <div class="col-12 col-md-6 col-lg-4">
      <MissionPanel :fleet="fleet" :mission="mission" />
    </div>
    <div class="col-12 col-md-6 col-lg-4">
      <MissionPanel :fleet="fleet" :mission="archivedMission" />
    </div>
  </div>

  <Heading :level="HeadingLevelEnum.H2">Signup CTA</Heading>
  <p>
    Three peers in a plain group, not a segmented one: these submit rather than
    select, and nothing is chosen while this renders.
  </p>
  <div class="row">
    <div class="col-12 col-lg-6">
      <EventSignupCta
        :fleet-slug="fleet.slug"
        :event="openEvent"
        :signups-locked="false"
      />
    </div>
    <div class="col-12 col-lg-6">
      <EventSignupCta
        :fleet-slug="fleet.slug"
        :event="openEvent"
        signups-locked
      />
    </div>
  </div>

  <Heading :level="HeadingLevelEnum.H2">Slot rows</Heading>
  <p>
    List rows sharing one hairline, not nested cards. The second row is yours —
    the left rail is <code>metrics-card__tile--primary</code>'s, and the chip
    carries an icon as well as a tint.
  </p>
  <div class="row">
    <div class="col-12 col-lg-8">
      <div class="vt-surface">
        <EventSlotRow
          v-for="entry in slots"
          :key="entry.id"
          :slot-data="entry"
          :fleet="fleet"
          :event="openEvent"
          :current-user-id="CURRENT_USER"
          :signups-locked="false"
          signups-open
        />
      </div>
    </div>
  </div>

  <Heading :level="HeadingLevelEnum.H2">Your signup</Heading>
  <p>
    The status is a pill: confirmed and tentative take a colour, the states that
    leave the seat open stay neutral.
  </p>
  <div class="row">
    <div
      v-for="entry in ownSignups"
      :key="entry.id"
      class="col-12 col-lg-6 vt-stack"
    >
      <YourSignupPanel
        :signup="entry"
        slot-title="Hull-C — Pilot"
        context-label="Convoy"
        :fleet-slug="fleet.slug"
        :event-slug="openEvent.slug"
      />
    </div>
  </div>

  <Heading :level="HeadingLevelEnum.H2">Unassigned signups</Heading>
  <UnassignedSignups
    :fleet="fleet"
    :event="openEvent as FleetEventExtended"
    :signups="unassigned"
  />

  <Heading :level="HeadingLevelEnum.H2">Ship card</Heading>
  <p>
    Cover height comes from <code>--panel-image-height</code>; the requirements
    are metrics rows, each with its own label now that the icon strip is gone.
    The second has no image, so the placeholder shows.
  </p>
  <div class="vt-cards">
    <EventShipCard
      :fleet="fleet"
      :event="openEvent"
      :team="team"
      :ship="ship()"
      :current-user-id="CURRENT_USER"
      signups-open
    />
    <EventShipCard
      :fleet="fleet"
      :event="openEvent"
      :team="team"
      :ship="ship({ id: 'ship-2', title: 'Any medium freighter' })"
      :current-user-id="CURRENT_USER"
      signups-open
    />
    <EventShipCard
      :fleet="fleet"
      :event="openEvent"
      :team="team"
      :ship="dedicatedShip"
      :current-user-id="CURRENT_USER"
      signups-open
    />
    <EventShipCard
      :fleet="fleet"
      :event="openEvent"
      :team="team"
      :ship="listedShip"
      :current-user-id="CURRENT_USER"
      signups-open
    />
    <EventShipCard
      :fleet="fleet"
      :event="openEvent"
      :team="team"
      :ship="broughtShip"
      :current-user-id="CURRENT_USER"
      signups-open
    />
  </div>

  <Heading :level="HeadingLevelEnum.H2">Calendar</Heading>
  <p>
    The month grid, driven through the library's own custom properties. Its
    toolbar is the panel's head — the paginator and the view switch are a plain
    group and a segmented one. Events sit around today so the cells are not
    empty.
  </p>
  <CalendarGrid :fleet="fleet" :events="calendarEvents" view="month" />

  <p>The same events in the week view.</p>
  <CalendarGrid :fleet="fleet" :events="calendarEvents" view="week" />

  <p>
    The compact week the fleet dashboard embeds on a desk: one row of days, with
    each event as a cover card.
  </p>
  <CalendarGrid
    :fleet="fleet"
    :events="calendarEvents"
    view="week"
    compact
    data-test="calendar-compact"
  />

  <Heading :level="HeadingLevelEnum.H2">Team card</Heading>
  <p>
    A titled sub-surface, so a slim panel with a divider under its head rather
    than the full frame — the same treatment the mission team card carries.
    Read-only here; the edit page passes <code>editable</code>.
  </p>
  <EventTeamCard
    :fleet="fleet"
    :event="openEvent"
    :team="populatedTeam"
    :current-user-id="CURRENT_USER"
    signups-open
  />
</template>

<style lang="scss" scoped>
// Cards, not buttons: they top-align and want the wider gutter.
.vt-cards {
  display: flex;
  flex-wrap: wrap;
  align-items: flex-start;
  gap: 20px;
  margin-bottom: 20px;
}

.vt-stack {
  margin-bottom: 20px;
}

// Slot rows are designed to sit inside a panel body, so the rig gives them one.
.vt-surface {
  background: var(--color-surface, rgb(39 43 48 / 0.9));
  border: 1px solid var(--color-edge-soft, rgb(122 130 136 / 0.28));
  border-radius: var(--radius-surface-slim, 12px);
  padding: 4px 18px;
  margin-bottom: 20px;
}
</style>
