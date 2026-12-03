<script lang="ts">
export default {
  name: "FleetEventsShipCard",
};
</script>

<script lang="ts" setup>
import DuotoneGlyph from "@/shared/components/DuotoneGlyph/index.vue";
import { SHIP_GLYPH } from "@/shared/glyphs/ships";
import Markdown from "@/shared/components/Markdown/index.vue";
import LoadoutMarker from "@/shared/components/LoadoutMarker/index.vue";
import { useQueryClient } from "@tanstack/vue-query";
import Panel from "@/shared/components/base/Panel/index.vue";
import PanelHeading from "@/shared/components/base/Panel/Heading/index.vue";
import { PanelHeadingShadowEnum } from "@/shared/components/base/Panel/Heading/types";
import PanelBody from "@/shared/components/base/Panel/Body/index.vue";
import BtnDropdown from "@/shared/components/base/BtnDropdown/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import {
  BtnSizesEnum,
  BtnVariantsEnum,
} from "@/shared/components/base/Btn/types";
import { PanelRoundedEnum } from "@/shared/components/base/Panel/types";
import { HeadingLevelEnum } from "@/shared/components/base/Heading/types";
import EventSlotList from "@/frontend/components/Fleets/Events/EventSlotList/index.vue";
import EventSlotRow from "@/frontend/components/Fleets/Events/EventSlotRow/index.vue";
import {
  type Fleet,
  type FleetEvent,
  type FleetEventShip,
  type FleetEventTeam,
  type FleetEventSlot,
  type FleetEventSignupVehicle,
  getModelQueryKey,
  model as fetchModel,
  useDestroyFleetEventShip,
} from "@/services/fyApi";
import {
  type LoadoutViewVehicle,
  useVehicleModals,
} from "@/frontend/composables/useVehicleModals";
import { useI18n } from "@/shared/composables/useI18n";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { useComlink } from "@/shared/composables/useComlink";
import { AppConfirmTonesEnum } from "@/shared/components/AppConfirm/types";

type Props = {
  fleet: Fleet;
  event: FleetEvent;
  team: FleetEventTeam;
  ship: FleetEventShip;
  editable?: boolean;
  currentUserId?: string;
  signupsLocked?: boolean;
  signupsOpen?: boolean;
  ownActiveSlotId?: string | null;
  isManager?: boolean;
};

const props = withDefaults(defineProps<Props>(), {
  editable: false,
  currentUserId: undefined,
  signupsLocked: false,
  signupsOpen: undefined,
  ownActiveSlotId: null,
  isManager: false,
});

const { t } = useI18n();
const { displaySuccess, displayAlert, displayConfirm } = useAppNotifications();
const comlink = useComlink();

const openEditShipModal = () => {
  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/Fleets/Events/EventShipModal/index.vue"),
    props: {
      fleet: props.fleet,
      event: props.event,
      team: props.team,
      ship: props.ship,
    },
  });
};

const destroyMutation = useDestroyFleetEventShip();

const removeShip = () => {
  displayConfirm({
    tone: AppConfirmTonesEnum.DANGER,
    text: t("messages.fleets.eventShip.destroy.confirm"),
    confirmText: t("actions.delete"),
    onConfirm: async () => {
      try {
        await destroyMutation.mutateAsync({
          fleetSlug: props.fleet.slug,
          fleetEventSlug: props.event.slug,
          fleetEventTeamId: props.team.id,
          id: props.ship.id,
        });
        displaySuccess({
          text: t("messages.fleets.eventShip.destroy.success"),
        });
        comlink.emit("fleet-event-children-changed");
      } catch {
        displayAlert({ text: t("messages.fleets.eventShip.destroy.failure") });
      }
    },
  });
};

// A spot that names no model takes whatever its crew brings, so once someone
// signs up with a ship the card shows that ship instead of the placeholder.
const broughtVehicle = computed<FleetEventSignupVehicle | null>(() => {
  if (props.ship.model) return null;

  for (const slot of props.ship.slots ?? []) {
    const vehicle = slot.signups?.find(
      (signup) => signup.vehicle?.model,
    )?.vehicle;
    if (vehicle) return vehicle;
  }

  return null;
});

const broughtModel = computed(() => broughtVehicle.value?.model ?? null);

const queryClient = useQueryClient();
const { openLoadoutView } = useVehicleModals();

const openBroughtLoadout = async () => {
  const vehicle = broughtVehicle.value;
  if (!vehicle?.id || !vehicle.model?.slug || !vehicle.activeLoadout) return;

  const slug = vehicle.model.slug;
  const model = await queryClient.fetchQuery({
    queryKey: getModelQueryKey(slug),
    queryFn: () => fetchModel(slug),
  });

  const loadoutVehicle: LoadoutViewVehicle = {
    id: vehicle.id,
    name: vehicle.name,
    image: vehicle.model.image,
    model,
    activeLoadout: vehicle.activeLoadout,
  };

  openLoadoutView(loadoutVehicle);
};

const coverModel = computed(() => props.ship.model ?? broughtModel.value);

// The three-quarter render where the model has one, shown whole in the cover
// strip; a spot listing several models shows the first. Without a render the
// card falls back to the store image as its cover.
const angledImage = computed<string | undefined>(() => {
  const model = coverModel.value ?? props.ship.allowedModels?.[0];
  return model?.angledView?.mediumUrl || model?.angledView?.smallUrl;
});

const shipImage = computed<string | undefined>(() => {
  if (angledImage.value) return undefined;

  const img = coverModel.value?.image as
    | { mediumUrl?: string; smallUrl?: string }
    | undefined;
  return img?.mediumUrl || img?.smallUrl;
});

const hasShipImage = computed(() => !!shipImage.value);

const effectiveMinCrew = computed<number | null>(() => {
  const override = props.ship.filters?.minCrew;
  if (override != null) return override;
  return props.ship.model?.crew ?? null;
});

const minCrewIsOverride = computed(
  () => props.ship.filters?.minCrew != null && !!props.ship.model,
);

// Every requirement carries its own label now that these render as rows rather
// than as an icon strip: the label is what says which figure you are reading,
// so classification, focus and cargo can no longer rely on a glyph for it.
type StatItem = { label: string; value: string };

const filterStrip = computed<StatItem[]>(() => {
  if (props.ship.model) return [];
  if (props.ship.allowedModels?.length) return [];
  const f = props.ship.filters;
  if (!f) return [];
  const items: StatItem[] = [];
  if (f.classification)
    items.push({
      label: t("labels.fleets.missions.classification"),
      value: f.classification,
    });
  if (f.fociLabels?.length)
    items.push({
      label: t("labels.fleets.missions.focus"),
      value: f.fociLabels.join(", "),
    });
  if (f.minSize)
    items.push({
      label: t("labels.fleets.missions.minSize"),
      value: f.minSize,
    });
  if (f.maxSize)
    items.push({
      label: t("labels.fleets.missions.maxSize"),
      value: f.maxSize,
    });
  if (f.minCrew != null)
    items.push({
      label: t("labels.fleets.missions.minCrew"),
      value: String(f.minCrew),
    });
  if (f.minCargo != null)
    items.push({
      label: t("labels.fleets.missions.minCargo"),
      value: String(f.minCargo),
    });
  return items;
});

const headerTitle = computed(() => {
  if (broughtModel.value?.name)
    return props.ship.title || broughtModel.value.name;

  return props.ship.displayTitle ?? props.ship.title ?? "—";
});

const allowedModels = computed(() => props.ship.allowedModels ?? []);

// Whose ship this spot is, when it came from a flight or a Task Force.
const owner = computed(() => props.ship.vehicle?.username ?? null);

// A Task Force ship needs its owner online to fly, so an event that says so
// shows whether they have signed up. A flight's owner flies their own ship.
const ownerAttendance = computed(() => {
  if (!owner.value || !props.event.taskForceOwnersAttend) return null;
  if (!props.team.sourceTaskForceId) return null;
  if (props.ship.ownerSignedUp == null) return null;

  return props.ship.ownerSignedUp ? "signedUp" : "missing";
});

const subtitle = computed(() => {
  const modelName = coverModel.value?.name;
  if (modelName && headerTitle.value !== modelName) {
    return modelName;
  }

  // A listed spot has no single model to name, so the subtitle names the ships it
  // will take instead — that is the whole content of the spec.
  if (allowedModels.value.length) {
    return `${t("labels.fleets.missions.anyOf")} ${allowedModels.value
      .map((model) => model.name)
      .join(" · ")}`;
  }

  return null;
});
</script>

<template>
  <Panel
    class="event-ship-panel"
    :bg-image="shipImage"
    :bg-rounded="PanelRoundedEnum.TOP"
  >
    <template #default>
      <div
        v-if="angledImage"
        class="ship-placeholder ship-render"
        data-test="event-ship-render"
      >
        <img
          :src="angledImage"
          alt=""
          class="ship-render-image"
          loading="lazy"
        />
      </div>
      <div
        v-else-if="!hasShipImage"
        class="ship-placeholder"
        aria-hidden="true"
      >
        <DuotoneGlyph :glyph="SHIP_GLYPH" class="ship-placeholder-ship" />
        <i class="fa-solid fa-question ship-placeholder-question" />
      </div>
      <div v-if="broughtVehicle?.activeLoadout" class="ship-cover-overlay">
        <LoadoutMarker
          :loadout="broughtVehicle.activeLoadout"
          @open="openBroughtLoadout"
        />
      </div>
      <!-- Same gradient the event card's title gets. Unconditional: without a
           cover the heading still sits over the placeholder's art, and a listed
           spot names its ships in the subtitle right across it. -->
      <PanelHeading
        :level="HeadingLevelEnum.H4"
        :shadow="PanelHeadingShadowEnum.TOP"
        :class="{ 'ship-heading--placeholder': !hasShipImage }"
      >
        <template #default>
          <span class="ship-title-row">
            <span
              v-if="editable"
              v-tooltip="t('actions.reorder')"
              class="ship-drag-handle"
              :aria-label="t('actions.reorder')"
            >
              <i class="fa-light fa-grip-vertical" />
            </span>
            {{ headerTitle }}
          </span>
        </template>
        <template v-if="subtitle" #subtitle>
          <span class="ship-subtitle">{{ subtitle }}</span>
        </template>
        <template v-if="editable" #actions>
          <BtnDropdown
            :size="BtnSizesEnum.SM"
            :variant="BtnVariantsEnum.BARE"
            class="ship-context-menu"
            expand-left
            expand-bottom
          >
            <Btn :size="BtnSizesEnum.SM" @click="openEditShipModal">
              <i class="fa fa-pencil" />
              <span>{{ t("actions.edit") }}</span>
            </Btn>
            <Btn :size="BtnSizesEnum.SM" tone="danger" @click="removeShip">
              <i class="fa-light fa-trash" />
              <span>{{ t("actions.delete") }}</span>
            </Btn>
          </BtnDropdown>
        </template>
      </PanelHeading>
    </template>

    <!-- Below the cover. The heading is the only thing that belongs on it. -->
    <template #footer>
      <PanelBody>
        <div
          v-if="owner || effectiveMinCrew != null || filterStrip.length"
          class="metrics-card__rows"
        >
          <div
            v-if="owner"
            class="metrics-card__row"
            data-test="event-ship-owner"
          >
            <div class="metrics-card__row__label">
              {{ t("labels.fleets.events.shipOwner") }}
            </div>
            <div class="metrics-card__row__value">
              {{ owner }}
              <span
                v-if="ownerAttendance"
                class="event-ship-card__attendance"
                :class="`event-ship-card__attendance--${ownerAttendance}`"
                data-test="event-ship-owner-attendance"
              >
                {{
                  t(`labels.fleets.events.ownerAttendance.${ownerAttendance}`)
                }}
              </span>
            </div>
          </div>
          <div v-if="effectiveMinCrew != null" class="metrics-card__row">
            <div class="metrics-card__row__label">
              {{ t("labels.fleets.missions.minCrew") }}
            </div>
            <div class="metrics-card__row__value">
              {{ effectiveMinCrew }}
              <span v-if="minCrewIsOverride" class="event-ship-card__override">
                {{ t("labels.fleets.missions.minCrewOverride") }}
              </span>
            </div>
          </div>
          <div
            v-for="(item, idx) in filterStrip"
            :key="idx"
            class="metrics-card__row"
          >
            <div class="metrics-card__row__label">{{ item.label }}</div>
            <div class="metrics-card__row__value">{{ item.value }}</div>
          </div>
        </div>

        <Markdown
          v-if="ship.description"
          class="event-ship-card__desc"
          :source="ship.description"
        />

        <div class="event-ship-card__slots">
          <p class="metrics-card__section-label">
            {{ t("headlines.fleets.missions.slots") }}
          </p>
          <EventSlotList
            v-if="editable"
            slottable-type="FleetEventShip"
            :slottable-id="ship.id"
            :slots="ship.slots"
            editable
          />
          <div v-else>
            <EventSlotRow
              v-for="slot in ship.slots as FleetEventSlot[]"
              :key="slot.id"
              :slot-data="slot"
              :ship="ship"
              :fleet="fleet"
              :event="event"
              :current-user-id="currentUserId"
              :signups-locked="signupsLocked"
              :signups-open="signupsOpen"
              :own-active-slot-id="ownActiveSlotId"
              :is-manager="isManager"
            />
          </div>
        </div>
      </PanelBody>
    </template>
  </Panel>
</template>

<style lang="scss" scoped>
.event-ship-card__attendance {
  margin-left: 6px;
  font-size: 0.75rem;
}

.event-ship-card__attendance--signedUp {
  color: var(--color-success);
}

.event-ship-card__attendance--missing {
  color: var(--color-warning);
}

@import "@/shared/components/metricsCard";

/*
 * The cover height, replacing four :deep() rules into Panel's internals - two of
 * which stopped matching anything when the redesign collapsed .panel-inner into
 * .panel__inner, so the card had already lost its content offset.
 */
.event-ship-panel {
  --panel-image-height: 160px;
  width: 380px;
  min-width: 350px;
  // Cards in a row should not squeeze against each other...
  flex-shrink: 0;
  // ...but they must give way to the viewport. Without this the fixed 380px and
  // flex-shrink: 0 together meant the card could not fit a phone at all, and the
  // page scrolled sideways. The 350px floor still holds below roughly 380px of
  // available width.
  max-width: 100%;
}

/*
 * With a cover, Panel gives the image's strip its height and the rows start
 * below it. Without one the head would keep its natural height and the rows
 * would run through the placeholder art, so the head takes the strip itself.
 */
.ship-heading--placeholder {
  min-height: var(--panel-image-height, 160px);
  align-items: flex-start;
}

.ship-placeholder {
  position: absolute;
  /*
   * The cover's strip, not the whole card. inset: 0 stretched the gradient over
   * the slot rows as a watermark, and since it rounded only its top corners it
   * ran square past the card's rounded bottom. Same height the background image
   * occupies, so with or without one the art sits in the same place.
   */
  inset: 0 0 auto;
  height: var(--panel-image-height, 160px);
  display: flex;
  /* Low in the strip rather than centred: the heading's title and subtitle open
     at the top of the same 160px, and a listed spot's list ran straight through
     the question mark. */
  align-items: flex-end;
  justify-content: center;
  padding-bottom: 14px;
  background: linear-gradient(
    180deg,
    rgba(60, 70, 90, 0.4) 0%,
    rgba(20, 25, 35, 0.7) 100%
  );
  /* The panel's radius less its border, which is what the frame actually rounds
     to. $panelInnerBorderRadius is 20px and overhung it by 6. */
  border-top-left-radius: var(--radius-surface-inner, 14px);
  border-top-right-radius: var(--radius-surface-inner, 14px);
  pointer-events: none;
  z-index: 0;
}

/* The render is cut out, so it sits whole on the strip rather than being
   cropped to fill it the way a store image is. */
.ship-render {
  align-items: flex-end;
  padding: 0 24px 6px;
  background: radial-gradient(
    ellipse at 50% 75%,
    rgb(66 139 202 / 0.14),
    transparent 70%
  );
}

.ship-render-image {
  max-width: 100%;
  max-height: 112px;
  object-fit: contain;
  filter: drop-shadow(0 10px 14px rgb(0 0 0 / 0.7));
}

.ship-placeholder-ship {
  font-size: 4.5rem;
  color: rgba(255, 255, 255, 0.18);
}

.ship-placeholder-question {
  position: absolute;
  font-size: 1.6rem;
  color: rgba(255, 255, 255, 0.55);
  background: rgba(0, 0, 0, 0.55);
  border-radius: 50%;
  width: 2.4rem;
  height: 2.4rem;
  display: flex;
  align-items: center;
  justify-content: center;
}

/* A band along the cover's bottom edge rather than the whole cover: the marker
   centres itself on its container, and a ship's name can run to two lines here,
   so the cover's middle is where the second one lands. */
.ship-cover-overlay {
  position: absolute;
  top: calc(var(--panel-image-height, 160px) - 72px);
  left: 0;
  right: 0;
  height: 72px;
  pointer-events: none;
  z-index: 1;

  > * {
    pointer-events: auto;
  }
}

.ship-title-row {
  display: inline-flex;
  align-items: center;
  gap: 8px;
}

.ship-drag-handle {
  cursor: grab;
  color: var(--color-muted, #7a8288);
  font-size: 0.8125rem;
  letter-spacing: -0.15em;
  user-select: none;
}

/* Muted reads as secondary on a panel, but the heading never sits on one: it
   sits on a hull or on the placeholder's art. A listed spot names its ships
   here, so this is the card's substance rather than an aside. */
.ship-subtitle {
  font-size: 0.8125rem;
  color: var(--color-lifted, #eee);
}

/* The qualifier beside a value, borrowing the metrics tile's unit treatment
   rather than the 999px tinted pill it replaces. */
.event-ship-card__override {
  font-family: "Open Sans", sans-serif;
  font-weight: 600;
  font-size: 0.75rem;
  letter-spacing: 0.08em;
  color: var(--color-gray-light, #7a8288);
  margin-left: 6px;
}

.event-ship-card__desc {
  margin: 14px 0 0;
  font-size: 0.875rem;
  color: var(--color-muted, #7a8288);
}

.event-ship-card__slots {
  margin-top: 18px;
}
</style>
