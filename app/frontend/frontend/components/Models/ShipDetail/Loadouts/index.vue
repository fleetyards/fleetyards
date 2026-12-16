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
} from "@/services/fyApi";
import { useI18n } from "@/shared/composables/useI18n";
import { useComlink } from "@/shared/composables/useComlink";
import { useSessionStore } from "@/frontend/stores/session";
import {
  LOADOUT_DRAFT_QUERY,
  type LoadoutDraft,
  useLoadoutDraftStore,
} from "@/frontend/stores/loadoutDraft";

type Props = {
  model: ModelExtended;
};

const props = defineProps<Props>();

const { t } = useI18n();

const comlink = useComlink();

const sessionStore = useSessionStore();

const route = useRoute();

const router = useRouter();

const loadoutDraftStore = useLoadoutDraftStore();

// The API saves no loadout for a ship nobody can fly yet, and there are no
// slots to fit on one.
const flightReady = computed(
  () => props.model.productionStatus === ModelProductionStatusEnum.FLIGHT_READY,
);

const { data: loadouts } = useLoadouts(() => ({ modelId: props.model.id }), {
  query: {
    enabled: () => flightReady.value && sessionStore.isAuthenticated,
  },
});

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

const openEditor = (
  options: { loadoutId?: string; draft?: LoadoutDraft } = {},
) => {
  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/Vehicles/LoadoutModal/index.vue"),
    large: true,
    props: {
      model: props.model,
      editable: true,
      loadoutId: options.loadoutId,
      newLoadout: !options.loadoutId,
      draft: options.draft,
    },
  });
};

// Back from signing in with a fitting kept for this ship: it opens again,
// ready to save, and the address stops asking for it.
const resumeDraft = () => {
  if (route.query.loadout !== LOADOUT_DRAFT_QUERY) return;

  const query = { ...route.query };
  delete query.loadout;
  void router.replace({ query });

  if (!sessionStore.isAuthenticated) return;

  const draft = loadoutDraftStore.take(props.model.slug);
  if (draft) openEditor({ draft });
};

onMounted(resumeDraft);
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
      v-for="loadout in ownLoadouts"
      :key="loadout.id"
      :data-test="`ship-detail-loadout-${loadout.id}`"
      @click="openEditor({ loadoutId: loadout.id })"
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
  </BtnDropdown>
</template>
