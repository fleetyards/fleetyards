<script lang="ts">
export default {
  name: "FleetSquadronSlotCandidatesEditor",
};
</script>

<script lang="ts" setup>
import Btn from "@/shared/components/base/Btn/index.vue";
import {
  BtnSizesEnum,
  BtnVariantsEnum,
} from "@/shared/components/base/Btn/types";
import Avatar from "@/shared/components/Avatar/index.vue";
import Loader from "@/shared/components/Loader/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { useComlink } from "@/shared/composables/useComlink";
import {
  type LineupScope,
  isTaskForceScope,
} from "@/frontend/components/Fleets/Missions/useLineupApi";
import {
  type FleetSquadronSlotCandidate,
  useFleetMembers,
  useFleetSquadronMembers,
  useUpdateFleetSquadronFlightSlotCandidates,
  useUpdateFleetTaskForceSlotCandidates,
} from "@/services/fyApi";

type Props = {
  slot: {
    id: string;
    title: string;
    lead?: boolean;
    candidates?: FleetSquadronSlotCandidate[];
  };
  scope: LineupScope;
};

const props = defineProps<Props>();

const emit = defineEmits<{ saved: [] }>();

const { t } = useI18n();
const { displaySuccess, displayAlert } = useAppNotifications();
const comlink = useComlink();

const fleetSlug = computed(() => props.scope.fleetSlug);
const squadronSlug = computed(() => props.scope.squadronSlug ?? "");

// A flight's seats go to its squadron's members; a Task Force has no
// squadron, so its seats go to anybody in the fleet.
const onTaskForce = isTaskForceScope(props.scope);

const { data: squadronMembers, isLoading: squadronLoading } =
  useFleetSquadronMembers(
    fleetSlug,
    squadronSlug,
    computed(() => ({ perPage: "all" })),
    { query: { enabled: !onTaskForce } },
  );

const { data: fleetMembers, isLoading: fleetLoading } = useFleetMembers(
  fleetSlug,
  computed(() => ({
    perPage: "all",
    q: { stateIn: ["accepted"], s: ["username asc"] } as never,
  })),
  { query: { enabled: onTaskForce } },
);

const members = computed(() =>
  onTaskForce ? fleetMembers.value : squadronMembers.value,
);
const membersLoading = computed(() =>
  onTaskForce ? fleetLoading.value : squadronLoading.value,
);

// A seat is a seat on its ship, or one for the whole flight -- either way
// there is no ship to pick per member, so a member is all an entry names.
interface Entry {
  username: string;
}

const entries = ref<Entry[]>(
  (props.slot.candidates ?? []).map((candidate) => ({
    username: candidate.username ?? "",
  })),
);

const initial = JSON.stringify(entries.value);
const dirty = computed(() => JSON.stringify(entries.value) !== initial);

const available = computed(() =>
  (members.value?.items ?? []).filter(
    (member) =>
      !entries.value.some((entry) => entry.username === member.username),
  ),
);

const add = (username: string) => {
  entries.value = [...entries.value, { username }];
};

const remove = (index: number) => {
  entries.value = entries.value.filter((_entry, at) => at !== index);
};

const move = (index: number, offset: number) => {
  const target = index + offset;
  if (target < 0 || target >= entries.value.length) return;

  const next = [...entries.value];
  [next[index], next[target]] = [next[target], next[index]];
  entries.value = next;
};

const flightMutation = useUpdateFleetSquadronFlightSlotCandidates();
const taskForceMutation = useUpdateFleetTaskForceSlotCandidates();

const save = () =>
  onTaskForce
    ? taskForceMutation.mutateAsync({
        fleetSlug: props.scope.fleetSlug,
        fleetTaskForceSlug: props.scope.taskForceSlug ?? "",
        id: props.slot.id,
        data: { candidates: entries.value },
      })
    : flightMutation.mutateAsync({
        fleetSlug: props.scope.fleetSlug,
        fleetSquadronSlug: squadronSlug.value,
        fleetSquadronFlightId: props.scope.flightId ?? "",
        id: props.slot.id,
        data: { candidates: entries.value },
      });

const onSubmit = async () => {
  await save()
    .then(() => {
      displaySuccess({
        text: t("messages.fleet.squadrons.flights.candidates.success"),
      });
      comlink.emit("mission-children-changed");
      if (onTaskForce) comlink.emit("fleet-task-forces-changed");
      emit("saved");
    })
    .catch(() => {
      displayAlert({
        text: t("messages.fleet.squadrons.flights.candidates.failure"),
      });
    });
};

const pending = computed(
  () => flightMutation.isPending.value || taskForceMutation.isPending.value,
);

defineExpose({ submit: onSubmit, dirty, pending });
</script>

<template>
  <div class="candidates-editor">
    <p class="candidates-hint">
      {{
        onTaskForce
          ? t("taskForces.lineup.crewHint")
          : t("texts.fleet.squadrons.flights.candidatesHint")
      }}
    </p>

    <ol v-if="entries.length" class="candidates-order">
      <li
        v-for="(entry, index) in entries"
        :key="entry.username"
        class="candidates-order__row"
        :data-test="`slot-candidate-${entry.username}`"
      >
        <span class="candidates-order__rank">
          {{
            index === 0
              ? t("labels.fleet.squadrons.flights.primary")
              : t("labels.fleet.squadrons.flights.alternate", { count: index })
          }}
        </span>
        <span class="candidates-order__name">{{ entry.username }}</span>
        <Btn
          :size="BtnSizesEnum.SM"
          :variant="BtnVariantsEnum.BARE"
          :disabled="index === 0"
          :aria-label="t('actions.moveUp')"
          @click="move(index, -1)"
        >
          <i class="fa-light fa-arrow-up" />
        </Btn>
        <Btn
          :size="BtnSizesEnum.SM"
          :variant="BtnVariantsEnum.BARE"
          :disabled="index === entries.length - 1"
          :aria-label="t('actions.moveDown')"
          @click="move(index, 1)"
        >
          <i class="fa-light fa-arrow-down" />
        </Btn>
        <Btn
          :size="BtnSizesEnum.SM"
          :variant="BtnVariantsEnum.BARE"
          :aria-label="t('actions.remove')"
          @click="remove(index)"
        >
          <i class="fa-light fa-xmark" />
        </Btn>
      </li>
    </ol>

    <Loader v-if="membersLoading" :loading="true" inline />

    <div v-else-if="available.length" class="candidates-pool">
      <button
        v-for="member in available"
        :key="member.id"
        type="button"
        class="candidates-pool__member"
        :data-test="`slot-candidate-option-${member.username}`"
        @click="add(member.username)"
      >
        <Avatar :avatar="member.avatar?.smallUrl" size="small" />
        <span>{{ member.username }}</span>
        <i class="fa-solid fa-circle-plus" />
      </button>
    </div>
  </div>
</template>

<style lang="scss" scoped>
.candidates-hint {
  margin-top: 0;
  color: var(--color-muted, #7a8288);
}

.candidates-order {
  display: flex;
  flex-direction: column;
  gap: 6px;
  margin: 0 0 16px;
  padding: 0;
  list-style: none;
}

.candidates-order__row {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 8px;
}

.candidates-order__rank {
  min-width: 90px;
  font-size: 0.75rem;
  color: var(--color-muted, #7a8288);
}

.candidates-order__name {
  flex: 1;
  min-width: 100px;
  font-weight: 600;
}

.candidates-pool {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(160px, 1fr));
  gap: 8px;
}

.candidates-pool__member {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 8px;
  border: 1px solid var(--color-edge-soft, rgb(122 130 136 / 0.28));
  border-radius: var(--radius-control-bare, 6px);
  background: transparent;
  color: inherit;
  cursor: pointer;

  span {
    flex: 1;
    text-align: left;
  }
}
</style>
