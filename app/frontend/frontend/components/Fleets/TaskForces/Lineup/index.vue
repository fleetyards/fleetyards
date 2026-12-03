<script lang="ts">
export default {
  name: "FleetTaskForceLineup",
};
</script>

<script lang="ts" setup>
import Btn from "@/shared/components/base/Btn/index.vue";
import Avatar from "@/shared/components/Avatar/index.vue";
import {
  BtnSizesEnum,
  BtnVariantsEnum,
} from "@/shared/components/base/Btn/types";
import LazyImage from "@/shared/components/LazyImage/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { useComlink } from "@/shared/composables/useComlink";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import {
  type LineupScope,
  useLineupApi,
} from "@/frontend/components/Fleets/Missions/useLineupApi";
import { useSlotTitle } from "@/frontend/composables/useSlotTitle";
import Sortable from "sortablejs";
import {
  FleetTaskForceVehicleReadinessEnum,
  type FleetTaskForce,
  type MissionShip,
  type MissionSlot,
} from "@/services/fyApi";

type Props = {
  fleetSlug: string;
  taskForce: FleetTaskForce;
  editable?: boolean;
};

const props = withDefaults(defineProps<Props>(), { editable: false });

const { t } = useI18n();
const comlink = useComlink();
const { displayAlert } = useAppNotifications();
const slotTitle = useSlotTitle();

const scope = computed<LineupScope>(() => ({
  fleetSlug: props.fleetSlug,
  taskForceSlug: props.taskForce.slug,
  teamId: props.taskForce.teamId ?? "",
}));

const lineup = useLineupApi(() => scope.value);

const ships = ref<MissionShip[]>([...(props.taskForce.ships ?? [])]);

watch(
  () => props.taskForce.ships,
  (value) => {
    ships.value = [...(value ?? [])];
  },
);

const entryFor = (ship: MissionShip) =>
  props.taskForce.vehicles.find(
    (entry) => entry.vehicle.id === ship.vehicle?.id,
  );

// A ship in drydock is in the lineup but stays behind when it is fielded.
const inDrydock = (ship: MissionShip) =>
  entryFor(ship)?.readiness === FleetTaskForceVehicleReadinessEnum.drydock;

const imageUrl = (ship: MissionShip) =>
  ship.model?.angledView?.smallUrl || ship.model?.image?.smallUrl;

const title = (ship: MissionShip) =>
  ship.displayTitle ?? ship.vehicle?.name ?? ship.model?.name;

const meta = (ship: MissionShip) => {
  const owner = ship.vehicle?.username
    ? t("taskForces.ship.owner", { username: ship.vehicle.username })
    : null;
  const model = ship.model?.name !== title(ship) ? ship.model?.name : null;

  return [model, owner].filter(Boolean).join(" · ");
};

// The pilot first, then the ship's own order.
const seats = (ship: MissionShip) =>
  [...(ship.slots ?? [])].sort((a, b) => {
    if (a.role === "pilot" && b.role !== "pilot") return -1;
    if (b.role === "pilot" && a.role !== "pilot") return 1;

    return a.position - b.position;
  });

const seatIcon = (seat: MissionSlot) => {
  if (seat.role === "pilot") return "fa-light fa-steering-wheel";
  if (seat.role === "captain") return "fa-light fa-user-tie";

  return "fa-light fa-user";
};

const seatHint = (seat: MissionSlot) => {
  const [usual, ...alternates] = seat.candidates ?? [];
  if (usual) {
    return alternates.length
      ? t("taskForces.lineup.usuallyThen", {
          name: usual.username,
          names: alternates.map((candidate) => candidate.username).join(", "),
        })
      : t("taskForces.lineup.usually", { name: usual.username });
  }

  return seat.role === "pilot"
    ? t("taskForces.lineup.pilotSeat")
    : t("taskForces.lineup.openSeat");
};

const openSeats = (ship: MissionShip) => {
  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/Fleets/Squadrons/ShipSeatsModal/index.vue"),
    props: {
      scope: scope.value,
      shipId: ship.id,
      shipTitle: title(ship),
      editable: props.editable,
    },
  });
};

const container = ref<HTMLElement | null>(null);
let sortable: Sortable | null = null;

const initSortable = () => {
  sortable?.destroy();
  sortable = null;
  if (!container.value || !props.editable) return;

  sortable = Sortable.create(container.value, {
    animation: 150,
    handle: ".tf-lineup__grip",
    draggable: "[data-ship-id]",
    onEnd: ({ item, from, oldIndex, newIndex }) => {
      if (oldIndex === undefined || newIndex === undefined) return;
      if (oldIndex === newIndex) return;

      // Vue owns these nodes: the move is put back and replayed on the data,
      // or the next render patches against a DOM it no longer matches.
      from.insertBefore(
        item,
        from.children[oldIndex + (newIndex < oldIndex ? 1 : 0)] ?? null,
      );

      const reordered = [...ships.value];
      const [moved] = reordered.splice(oldIndex, 1);
      reordered.splice(newIndex, 0, moved);
      ships.value = reordered;

      void lineup
        .sortShips(reordered.map((ship) => ship.id))
        .then(() => comlink.emit("fleet-task-forces-changed"))
        .catch(() => {
          comlink.emit("fleet-task-forces-changed");
          displayAlert({
            text: t("messages.fleets.missionShip.update.failure"),
          });
        });
    },
  });
};

const hasShips = computed(() => ships.value.length > 0);

watch([hasShips, () => props.editable], () => void nextTick(initSortable));

onMounted(() => void nextTick(initSortable));
onUnmounted(() => sortable?.destroy());
</script>

<template>
  <div
    v-if="ships.length"
    ref="container"
    class="tf-lineup"
    data-test="task-force-lineup"
  >
    <section
      v-for="ship in ships"
      :key="ship.id"
      class="tf-lineup__ship"
      :class="{ 'tf-lineup__ship--drydock': inDrydock(ship) }"
      :data-ship-id="ship.id"
      :data-test="`task-force-lineup-ship-${ship.id}`"
    >
      <header class="tf-lineup__header">
        <span
          v-if="editable"
          v-tooltip="t('actions.reorder')"
          class="tf-lineup__grip"
          :aria-label="t('actions.reorder')"
        >
          <i class="fa-light fa-grip-vertical" />
        </span>
        <LazyImage
          :src="imageUrl(ship)"
          :alt="ship.model?.name"
          class="tf-lineup__image"
        />
        <div class="tf-lineup__names">
          <span class="tf-lineup__title">{{ title(ship) }}</span>
          <span v-if="meta(ship)" class="tf-lineup__meta">
            {{ meta(ship) }}
          </span>
          <span v-if="inDrydock(ship)" class="tf-lineup__drydock">
            <i class="fa-light fa-screwdriver-wrench" aria-hidden="true" />
            {{ t("taskForces.lineup.staysBehind") }}
          </span>
        </div>
        <Btn
          :size="BtnSizesEnum.SM"
          :variant="BtnVariantsEnum.GHOST"
          :data-test="`task-force-lineup-seats-${ship.id}`"
          @click="openSeats(ship)"
        >
          {{
            editable
              ? t("taskForces.lineup.editSeats")
              : t("taskForces.lineup.seats", {
                  count: ship.slots?.length ?? 0,
                })
          }}
        </Btn>
      </header>

      <ul class="tf-lineup__seats">
        <li
          v-for="seat in seats(ship)"
          :key="seat.id"
          class="tf-lineup__seat"
          :class="{ 'tf-lineup__seat--crewed': seat.candidates?.length }"
          :data-test="`task-force-lineup-seat-${seat.id}`"
        >
          <Avatar
            v-if="seat.candidates?.length"
            :avatar="seat.candidates[0].avatar?.smallUrl"
            size="small"
          />
          <i v-else :class="seatIcon(seat)" aria-hidden="true" />
          <div class="tf-lineup__seat-text">
            <span class="tf-lineup__seat-title">{{ slotTitle(seat) }}</span>
            <span class="tf-lineup__seat-hint">{{ seatHint(seat) }}</span>
          </div>
        </li>
      </ul>
    </section>
  </div>
  <p v-else class="tf-lineup__empty" data-test="task-force-lineup-empty">
    {{ t("taskForces.lineup.empty") }}
  </p>
</template>

<style lang="scss" scoped>
.tf-lineup {
  display: flex;
  flex-direction: column;
  gap: 26px;
}

.tf-lineup__ship {
  display: flex;
  flex-direction: column;
  gap: 10px;
}

.tf-lineup__ship--drydock .tf-lineup__image {
  opacity: 0.55;
}

.tf-lineup__header {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 14px;
}

.tf-lineup__grip {
  color: var(--color-muted);
  cursor: grab;
}

.tf-lineup__image {
  width: 96px;
  height: 54px;
  border-radius: 6px;
  object-fit: cover;
}

.tf-lineup__names {
  display: flex;
  flex: 1;
  flex-direction: column;
  min-width: 0;
}

.tf-lineup__title {
  color: var(--color-lifted);
  font-size: 1.0625rem;
  font-weight: 600;
}

.tf-lineup__meta {
  color: var(--color-text-dim);
  font-size: 0.8125rem;
}

.tf-lineup__drydock {
  color: var(--color-danger);
  font-size: 0.8125rem;
}

.tf-lineup__seats {
  display: flex;
  flex-direction: column;
  gap: 8px;
  margin: 0;
  padding: 0;
  list-style: none;
}

// Dashed: nobody sits here until the op fills it.
.tf-lineup__seat {
  display: grid;
  grid-template-columns: 28px minmax(0, 1fr);
  align-items: center;
  gap: 12px;
  padding: 9px 12px;
  border: 1px dashed var(--color-edge);
  border-radius: 8px;
  color: var(--color-muted);
}

.tf-lineup__seat--crewed {
  border-style: solid;
  border-color: var(--color-edge-faint);
  color: var(--color-text);
}

.tf-lineup__seat-text {
  display: flex;
  flex-direction: column;
  min-width: 0;
}

.tf-lineup__seat-title {
  color: var(--color-lifted);
}

.tf-lineup__seat-hint {
  color: var(--color-text-dim);
  font-size: 0.8125rem;
}

.tf-lineup__empty {
  margin: 0;
  padding: 12px;
  border: 1px dashed var(--color-edge-soft);
  border-radius: 8px;
  color: var(--color-text-dim);
  text-align: center;
}
</style>
