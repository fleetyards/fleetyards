<script lang="ts">
export default {
  name: "ShipDetailLoadouts",
};
</script>

<script lang="ts" setup>
import Btn from "@/shared/components/base/Btn/index.vue";
import BtnDropdown from "@/shared/components/base/BtnDropdown/index.vue";
import { BtnSizesEnum } from "@/shared/components/base/Btn/types";
import {
  type ModelExtended,
  ModelProductionStatusEnum,
  VehicleLoadoutKindEnum,
  useLoadouts,
  usePublicLoadout,
} from "@/services/fyApi";
import { useI18n } from "@/shared/composables/useI18n";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import {
  type SystemLoadout,
  useSystemLoadouts,
} from "@/frontend/composables/useSystemLoadouts";
import { useShipLoadoutEditor } from "@/frontend/composables/useShipLoadoutEditor";
import { compareLoadoutsRoute } from "@/frontend/utils/compareShip";
import { useSessionStore } from "@/frontend/stores/session";
import { useLoadoutDraftStore } from "@/frontend/stores/loadoutDraft";

type Props = {
  model: ModelExtended;
};

const props = defineProps<Props>();

// The loadout the page shows the ship with.
const applied = defineModel<SystemLoadout>("applied");

const { t } = useI18n();

const { displayAlert } = useAppNotifications();

const sessionStore = useSessionStore();

const loadoutDraftStore = useLoadoutDraftStore();

// The API saves no loadout for a ship nobody can fly yet, and there are no
// slots to fit on one.
const flightReady = computed(
  () => props.model.productionStatus === ModelProductionStatusEnum.FLIGHT_READY,
);

const { data: loadouts, isLoading: loadoutsLoading } = useLoadouts(
  () => ({ modelId: props.model.id }),
  {
    query: {
      enabled: () => flightReady.value && sessionStore.isAuthenticated,
    },
  },
);

// A link is read on the site it points to; only a fitting of our own opens
// in the editor.
const ownLoadouts = computed(() =>
  (loadouts.value ?? []).filter(
    (loadout) => loadout.kind === VehicleLoadoutKindEnum.FLEETYARDS,
  ),
);

const linkedLoadouts = computed(() =>
  (loadouts.value ?? []).filter(
    (loadout) => loadout.kind === VehicleLoadoutKindEnum.LINK && loadout.url,
  ),
);

const { systemLoadouts, isLoading: systemLoading } = useSystemLoadouts(
  () => props.model,
);

// Beside the ship as it comes, and few enough to read at a glance.
const MAX_COMPARED = 3;

const compareRoute = computed(() =>
  compareLoadoutsRoute(
    props.model.slug,
    [...ownLoadouts.value, ...systemLoadouts.value]
      .slice(0, MAX_COMPARED)
      .map((loadout) => loadout.id),
  ),
);

const { openEditor } = useShipLoadoutEditor(() => props.model);

// The page follows what the reader does to the loadout it shows: an edit, and
// one that is gone.
watch([ownLoadouts, systemLoadouts], () => {
  const shown = applied.value;
  if (!shown || loadoutsLoading.value || systemLoading.value) return;

  applied.value = (
    shown.system ? systemLoadouts.value : ownLoadouts.value
  ).find((loadout) => loadout.id === shown.id);
});

const route = useRoute();
const router = useRouter();

// A contract links to the loadout it rewards, and the loadouts page to one a
// player listed.
const linkedId = computed(() => {
  const value = route.query.loadout;

  return typeof value === "string" ? value : "";
});

const ownLinked = computed(() =>
  ownLoadouts.value.find((loadout) => loadout.id === linkedId.value),
);

const systemLinked = computed(() =>
  systemLoadouts.value.find((loadout) => loadout.id === linkedId.value),
);

const { data: listedLinked, isError: listedMissing } = usePublicLoadout(
  linkedId,
  {
    query: {
      enabled: () =>
        !!linkedId.value &&
        flightReady.value &&
        !loadoutsLoading.value &&
        !systemLoading.value &&
        !ownLinked.value &&
        !systemLinked.value,
      retry: false,
    },
  },
);

// It opens once and leaves the address, so going back to the page does not
// open it again. The reader's own opens as theirs, not as a copy.
watch(
  [linkedId, ownLinked, systemLinked, listedLinked, listedMissing],
  () => {
    if (!linkedId.value) return;

    const listed =
      listedLinked.value?.id === linkedId.value &&
      listedLinked.value.model.id === props.model.id
        ? listedLinked.value
        : undefined;
    const source = systemLinked.value ?? listed;

    if (ownLinked.value) openEditor({ loadoutId: ownLinked.value.id });
    else if (source) openEditor({ basedOn: source });
    else if (listedMissing.value) {
      displayAlert({ text: t("messages.vehicleLoadout.notListed") });
    } else return;

    const { loadout: _, ...query } = route.query;
    void router.replace({ query, hash: route.hash });
  },
  { immediate: true },
);

// Back and signed in with a fitting kept for this ship: it opens again, ready
// to save. Watched rather than read on mount, as a session restored after an
// OAuth redirect signs in only after the page is up.
watch(
  () => sessionStore.isAuthenticated,
  (signedIn) => {
    if (!signedIn) return;

    const draft = loadoutDraftStore.take(props.model.slug);
    if (draft) openEditor({ draft });
  },
  { immediate: true },
);
</script>

<template>
  <BtnDropdown
    v-if="flightReady"
    :size="BtnSizesEnum.SM"
    expand-left
    data-test="ship-detail-loadouts"
  >
    <template #label>
      <i class="fa-duotone fa-screwdriver-wrench" />
      <span>{{ t("labels.shipDetail.loadouts") }}</span>
    </template>
    <Btn data-test="ship-detail-loadouts-new" @click="openEditor()">
      <i class="fa-light fa-plus" />
      <span>{{
        sessionStore.isAuthenticated
          ? t("actions.vehicleLoadout.newLoadout")
          : t("actions.vehicleLoadout.tryLoadout")
      }}</span>
    </Btn>
    <Btn
      v-if="ownLoadouts.length || systemLoadouts.length"
      :to="compareRoute"
      data-test="ship-detail-loadouts-compare"
    >
      <i class="fa-light fa-code-compare" />
      <span>{{ t("actions.compare.loadouts") }}</span>
    </Btn>
    <Btn
      :to="{ name: 'loadouts', query: { modelSlugEq: model.slug } }"
      data-test="ship-detail-loadouts-listed"
    >
      <i class="fa-light fa-users" />
      <span>{{ t("actions.vehicleLoadout.browseListed") }}</span>
    </Btn>
    <Btn
      v-for="loadout in ownLoadouts"
      :key="loadout.id"
      :active="applied?.id === loadout.id"
      :data-test="`ship-detail-loadout-${loadout.id}`"
      @click="applied = loadout"
    >
      <i class="fa-light fa-screwdriver-wrench" />
      <span>{{ loadout.name }}</span>
    </Btn>
    <Btn
      v-for="loadout in linkedLoadouts"
      :key="loadout.id"
      :href="loadout.url"
      :data-test="`ship-detail-loadout-${loadout.id}`"
    >
      <i class="fa-light fa-link" />
      <span>{{ loadout.name }}</span>
    </Btn>
    <template v-if="systemLoadouts.length">
      <span class="ship-detail-loadouts__group" role="presentation">
        {{ t("labels.loadout.system") }}
      </span>
      <Btn
        v-for="loadout in systemLoadouts"
        :key="loadout.id"
        :active="applied?.id === loadout.id"
        :data-test="`ship-detail-system-loadout-${loadout.id}`"
        @click="applied = loadout"
      >
        <i class="fa-light fa-award" />
        <span>{{ loadout.name }}</span>
      </Btn>
    </template>
  </BtnDropdown>
</template>

<style lang="scss" scoped>
.ship-detail-loadouts__group {
  display: block;
  padding: 10px 14px 4px;
  color: var(--color-text-dim);
  font-size: 0.75rem;
}
</style>
