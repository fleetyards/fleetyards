<script lang="ts">
export default {
  name: "LocationMyShips",
};
</script>

<script lang="ts" setup>
import MetricsCard from "@/frontend/components/Models/MetricsCard/index.vue";
import LocationName from "@/frontend/components/LocationName/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { useSessionStore } from "@/frontend/stores/session";
import { vehicleRoute } from "@/frontend/utils/vehicleSegment";
import type {
  HangarStarmapLastSeen,
  HangarStarmapShip,
  LocationLink,
} from "@/services/fyApi";

type Props = {
  ships: HangarStarmapShip[];
  lastSeen: HangarStarmapLastSeen | null;
  locationId: string;
};

const props = defineProps<Props>();

const { t, l } = useI18n();

const sessionStore = useSessionStore();

const COLLAPSED_LIMIT = 5;

const expanded = ref(false);

const visible = computed(() =>
  expanded.value ? props.ships : props.ships.slice(0, COLLAPSED_LIMIT),
);

// As on the people card: the place is only named where it is one inside the
// page's.
const placeBelow = (location: LocationLink) =>
  location.id !== props.locationId ? location : undefined;

const shipRoute = (ship: HangarStarmapShip) => {
  const username = sessionStore.currentUser?.username;
  if (!username) return undefined;

  return vehicleRoute(
    "hangar-vehicle",
    { id: ship.vehicleId, name: ship.name },
    username,
  );
};
</script>

<template>
  <MetricsCard
    class="location-my-ships"
    :title="t('labels.location.myShips')"
    variant="slim"
  >
    <template #head>
      <span
        class="location-my-ships__summary"
        :title="t('labels.location.myShipsPrivate')"
      >
        <i class="fa-duotone fa-lock" aria-hidden="true" />
        <span class="sr-only">{{ t("labels.location.myShipsPrivate") }}</span>
        {{ ships.length }}
      </span>
    </template>

    <ul class="location-my-ships__list">
      <li
        v-if="lastSeen"
        class="location-my-ships__row"
        data-test="location-my-last-flight"
      >
        <i
          class="fa-duotone fa-user-astronaut location-my-ships__icon"
          aria-hidden="true"
        />
        <span class="location-my-ships__body">
          <span class="location-my-ships__name">
            {{ t("labels.location.myLastFlight") }}
          </span>
          <LocationName
            v-if="placeBelow(lastSeen.location)"
            class="location-my-ships__place"
            :linked="placeBelow(lastSeen.location)"
          />
          <span class="location-my-ships__meta">
            {{ l(lastSeen.at, "datetime.formats.default") }}
          </span>
        </span>
      </li>
      <li
        v-for="ship in visible"
        :key="ship.vehicleId"
        class="location-my-ships__row"
        data-test="location-my-ship"
      >
        <img
          v-if="ship.angledView?.smallUrl"
          :src="ship.angledView.smallUrl"
          alt=""
          loading="lazy"
          class="location-my-ships__view"
          data-test="location-my-ship-view"
        />
        <i
          v-else
          class="fa-duotone fa-rocket location-my-ships__icon"
          aria-hidden="true"
        />
        <span class="location-my-ships__body">
          <router-link
            v-if="shipRoute(ship)"
            :to="shipRoute(ship)!"
            class="location-my-ships__name"
          >
            {{ ship.name || ship.modelName }}
          </router-link>
          <span v-else class="location-my-ships__name">
            {{ ship.name || ship.modelName }}
          </span>
          <LocationName
            v-if="placeBelow(ship.location)"
            class="location-my-ships__place"
            :linked="placeBelow(ship.location)"
          />
          <span class="location-my-ships__meta">
            <template v-if="ship.name">{{ ship.modelName }}</template>
            <i
              v-if="ship.locationSyncedAt"
              v-tooltip="t('labels.location.myShipsSynced')"
              class="fa-duotone fa-gamepad-modern"
              :aria-label="t('labels.location.myShipsSynced')"
              data-test="location-my-ship-synced"
            />
          </span>
        </span>
      </li>
    </ul>

    <button
      v-if="ships.length > COLLAPSED_LIMIT"
      type="button"
      class="location-my-ships__more"
      :aria-expanded="expanded"
      data-test="location-my-ships-more"
      @click="expanded = !expanded"
    >
      {{
        expanded
          ? t("labels.location.showFewer")
          : t("labels.location.showAll", { count: ships.length })
      }}
    </button>
  </MetricsCard>
</template>

<style lang="scss" scoped>
// The people card's rows, with the ship's angled view where a person has an
// avatar.
.location-my-ships {
  margin-bottom: 20px;

  &__summary {
    display: inline-flex;
    gap: 6px;
    align-items: center;
    font-size: 0.71875rem;
    color: var(--color-text-dim, #959595);
    font-variant-numeric: tabular-nums;
  }

  &__list {
    display: flex;
    flex-direction: column;
    gap: 10px;
    margin: 8px 0 0;
    padding: 0;
    list-style: none;
  }

  &__row {
    display: flex;
    gap: 10px;
    align-items: flex-start;
  }

  &__icon {
    flex: none;
    width: 40px;
    margin-top: 2px;
    text-align: center;
    color: var(--color-text-dim, #959595);
  }

  &__view {
    flex: none;
    width: 40px;
    height: 24px;
    object-fit: contain;
  }

  &__body {
    display: flex;
    flex-direction: column;
    gap: 2px;
    min-width: 0;
  }

  &__name {
    font-size: 0.8125rem;
    color: var(--color-lifted, #eee);
    overflow-wrap: anywhere;
  }

  &__place {
    font-size: 0.75rem;
    color: var(--color-text-dim, #959595);
  }

  &__meta {
    display: flex;
    gap: 6px;
    align-items: center;
    font-size: 0.71875rem;
    color: var(--color-text-dim, #959595);
  }

  &__more {
    min-height: 32px;
    margin-top: 10px;
    padding: 0 12px;
    border: 1px solid var(--color-edge-soft, rgb(122 130 136 / 0.28));
    border-radius: 6px;
    background: transparent;
    font: inherit;
    font-size: 0.8125rem;
    color: var(--color-text, #c8c8c8);
    cursor: pointer;
  }
}
</style>
