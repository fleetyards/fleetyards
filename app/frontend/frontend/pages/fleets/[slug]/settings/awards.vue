<script lang="ts">
export default {
  name: "FleetAwardsSettingsPage",
};
</script>

<script lang="ts" setup>
import type { Component } from "vue";
import Heading from "@/shared/components/base/Heading/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import BtnGroup from "@/shared/components/base/BtnGroup/index.vue";
import Loader from "@/shared/components/Loader/index.vue";
import Empty from "@/shared/components/Empty/index.vue";
import AwardMark from "@/frontend/components/Fleets/Awards/AwardMark/index.vue";
import FormToggle from "@/shared/components/base/FormToggle/index.vue";
import { HeadingLevelEnum } from "@/shared/components/base/Heading/types";
import { BtnSizesEnum, BtnTonesEnum } from "@/shared/components/base/Btn/types";
import { AppConfirmTonesEnum } from "@/shared/components/AppConfirm/types";
import { useI18n } from "@/shared/composables/useI18n";
import { useComlink } from "@/shared/composables/useComlink";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import {
  useFleetAwards,
  useFleetAwardTracks,
  useDestroyFleetAward,
  useDestroyFleetAwardTrack,
  useMoveFleetAward,
  useMoveFleetAwardTrack,
  useUpdateFleet,
  type Fleet,
  type FleetAward,
  type FleetAwardKindEnum,
  type FleetAwardTrack,
  type FleetMember,
} from "@/services/fyApi";

type Props = {
  fleet: Fleet;
  membership: FleetMember;
};

const props = defineProps<Props>();

const { t } = useI18n();

const comlink = useComlink();

const { displaySuccess, displayAlert, displayConfirm } = useAppNotifications();

const fleetSlug = computed(() => props.fleet.slug);

// The switch belongs to the fleet's own settings, so it is offered to those
// who may change them, not to everyone who manages awards.
const canShare = computed(
  () => props.membership.capabilities?.updateFleet ?? false,
);

const sharing = ref(false);

const shareToggleKey = ref(0);

const updateFleetMutation = useUpdateFleet();

// Saved on the switch itself, like the fleet's other single settings.
const onShareToggle = async (value: boolean) => {
  sharing.value = true;

  await updateFleetMutation
    .mutateAsync({ slug: fleetSlug.value, data: { publicAwards: value } })
    .then(() => {
      displaySuccess({ text: t("messages.fleet.update.success") });
      comlink.emit("fleet-update");
    })
    .catch(() => {
      shareToggleKey.value += 1;
      displayAlert({ text: t("messages.fleet.update.failure") });
    })
    .finally(() => {
      sharing.value = false;
    });
};

const {
  data: awardsData,
  isLoading,
  refetch: refetchAwards,
} = useFleetAwards(fleetSlug);

const { data: tracksData, refetch: refetchTracks } =
  useFleetAwardTracks(fleetSlug);

const refetch = () => Promise.all([refetchAwards(), refetchTracks()]);

const awardsUpdateComlink = ref<() => void>();

onMounted(() => {
  awardsUpdateComlink.value = comlink.on("fleet-awards-update", refetch);
});

onUnmounted(() => {
  awardsUpdateComlink.value?.();
});

const awards = computed<FleetAward[]>(() => awardsData.value?.items ?? []);

const tracks = computed<FleetAwardTrack[]>(() => tracksData.value?.items ?? []);

const awardsOfKind = (kind: FleetAwardKindEnum) =>
  awards.value.filter((award) => award.kind === kind && !award.trackId);

const ranksOf = (track: FleetAwardTrack) =>
  awards.value.filter((award) => award.trackId === track.id);

const sections = computed(() =>
  (["qualification", "commendation"] as const).map((kind) => ({
    kind,
    title: t(`fleetAwards.labels.kindsPlural.${kind}`),
    hint: t(`fleetAwards.labels.kindHints.${kind}`),
    awards: awardsOfKind(kind),
  })),
);

const openModal = (
  component: () => Promise<Component>,
  modalProps: Record<string, unknown>,
  wide = false,
) => {
  comlink.emit("open-modal", {
    component,
    props: { fleetSlug: fleetSlug.value, ...modalProps },
    wide,
  });
};

const openCatalogue = () =>
  openModal(
    () =>
      import("@/frontend/components/Fleets/Awards/AwardCatalogueModal/index.vue"),
    {},
    true,
  );

const openAward = (options: {
  award?: FleetAward;
  kind?: FleetAwardKindEnum;
  trackId?: string;
}) =>
  openModal(
    () => import("@/frontend/components/Fleets/Awards/AwardModal/index.vue"),
    options,
  );

const openTrack = (track?: FleetAwardTrack) =>
  openModal(
    () =>
      import("@/frontend/components/Fleets/Awards/AwardTrackModal/index.vue"),
    { track },
  );

const moveAwardMutation = useMoveFleetAward();

const moveTrackMutation = useMoveFleetAwardTrack();

const moving = ref(false);

// Positions are within the record's own list: its kind, or its track.
const moveAward = async (list: FleetAward[], award: FleetAward, by: number) => {
  const position = list.indexOf(award) + by;

  if (position < 0 || position >= list.length) return;

  moving.value = true;

  await moveAwardMutation
    .mutateAsync({
      fleetSlug: fleetSlug.value,
      id: award.id,
      data: { position },
    })
    .then(refetch)
    .catch(() => displayAlert({ text: t("fleetAwards.messages.save.failure") }))
    .finally(() => {
      moving.value = false;
    });
};

const moveTrack = async (track: FleetAwardTrack, by: number) => {
  const position = tracks.value.indexOf(track) + by;

  if (position < 0 || position >= tracks.value.length) return;

  moving.value = true;

  await moveTrackMutation
    .mutateAsync({
      fleetSlug: fleetSlug.value,
      id: track.id,
      data: { position },
    })
    .then(refetch)
    .catch(() => displayAlert({ text: t("fleetAwards.messages.save.failure") }))
    .finally(() => {
      moving.value = false;
    });
};

const destroyAwardMutation = useDestroyFleetAward();

const destroyTrackMutation = useDestroyFleetAwardTrack();

const destroyAward = (award: FleetAward) => {
  displayConfirm({
    tone: AppConfirmTonesEnum.DANGER,
    text: t("fleetAwards.messages.destroy.confirm", { name: award.name }),
    onConfirm: async () => {
      await destroyAwardMutation
        .mutateAsync({ fleetSlug: fleetSlug.value, id: award.id })
        .then(() => {
          displaySuccess({ text: t("fleetAwards.messages.destroy.success") });
          void refetch();
        })
        .catch(() =>
          displayAlert({ text: t("fleetAwards.messages.destroy.failure") }),
        );
    },
  });
};

const destroyTrack = (track: FleetAwardTrack) => {
  displayConfirm({
    tone: AppConfirmTonesEnum.DANGER,
    text: t("fleetAwards.messages.destroyTrack.confirm", { name: track.name }),
    onConfirm: async () => {
      await destroyTrackMutation
        .mutateAsync({ fleetSlug: fleetSlug.value, id: track.id })
        .then(() => {
          displaySuccess({ text: t("fleetAwards.messages.destroy.success") });
          void refetch();
        })
        .catch(() =>
          displayAlert({ text: t("fleetAwards.messages.destroy.failure") }),
        );
    },
  });
};
</script>

<template>
  <div class="awards-settings">
    <div class="awards-settings__intro">
      <p>{{ t("fleetAwards.labels.settingsHint") }}</p>
      <Btn data-test="open-award-catalogue" @click="openCatalogue">
        <i class="fa-duotone fa-books" />
        {{ t("fleetAwards.actions.catalogue") }}
      </Btn>
    </div>

    <FormToggle
      v-if="canShare"
      :key="shareToggleKey"
      :model-value="fleet.publicAwards"
      name="publicAwards"
      :label="t('fleetAwards.labels.publicAwards')"
      :info="t('fleetAwards.labels.publicAwardsHint')"
      :disabled="sharing"
      data-test="settings-public-awards"
      @update:model-value="onShareToggle"
    />

    <Loader :loading="isLoading" />

    <section
      v-for="section in sections"
      :key="section.kind"
      :data-test="`awards-${section.kind}`"
    >
      <Heading :level="HeadingLevelEnum.H2" mt>{{ section.title }}</Heading>
      <p class="awards-settings__hint">{{ section.hint }}</p>

      <ul v-if="section.awards.length" class="award-rows">
        <li v-for="award in section.awards" :key="award.id" class="award-row">
          <AwardMark class="award-row__mark" :award="award" />
          <div class="award-row__text">
            <strong>{{ award.name }}</strong>
            <small v-if="award.description">{{ award.description }}</small>
          </div>
          <BtnGroup>
            <Btn
              v-tooltip="t('actions.moveUp')"
              :size="BtnSizesEnum.SM"
              :disabled="moving || section.awards.indexOf(award) === 0"
              :aria-label="t('actions.moveUp')"
              @click="moveAward(section.awards, award, -1)"
            >
              <i class="fa-light fa-arrow-up" />
            </Btn>
            <Btn
              v-tooltip="t('actions.moveDown')"
              :size="BtnSizesEnum.SM"
              :disabled="
                moving ||
                section.awards.indexOf(award) === section.awards.length - 1
              "
              :aria-label="t('actions.moveDown')"
              @click="moveAward(section.awards, award, 1)"
            >
              <i class="fa-light fa-arrow-down" />
            </Btn>
            <Btn
              v-tooltip="t('actions.edit')"
              :size="BtnSizesEnum.SM"
              :aria-label="t('actions.edit')"
              @click="openAward({ award })"
            >
              <i class="fa-light fa-pencil" />
            </Btn>
            <Btn
              v-tooltip="t('actions.delete')"
              :size="BtnSizesEnum.SM"
              :tone="BtnTonesEnum.DANGER"
              :aria-label="t('actions.delete')"
              @click="destroyAward(award)"
            >
              <i class="fa-duotone fa-trash-alt" />
            </Btn>
          </BtnGroup>
        </li>
      </ul>
      <Empty v-else-if="!isLoading" :name="section.title" inline />

      <Btn
        :size="BtnSizesEnum.SM"
        :data-test="`new-${section.kind}`"
        @click="openAward({ kind: section.kind })"
      >
        <i class="fa-light fa-plus" />
        {{ t(`fleetAwards.actions.new.${section.kind}`) }}
      </Btn>
    </section>

    <section data-test="awards-tracks">
      <Heading :level="HeadingLevelEnum.H2" mt>
        {{ t("fleetAwards.labels.tracks") }}
      </Heading>
      <p class="awards-settings__hint">
        {{ t("fleetAwards.labels.kindHints.rank") }}
      </p>

      <div
        v-for="track in tracks"
        :key="track.id"
        class="award-track"
        :data-test="`award-track-${track.id}`"
      >
        <div class="award-track__head">
          <Heading :level="HeadingLevelEnum.H3">{{ track.name }}</Heading>
          <BtnGroup>
            <Btn
              v-tooltip="t('actions.moveUp')"
              :size="BtnSizesEnum.SM"
              :disabled="moving || tracks.indexOf(track) === 0"
              :aria-label="t('actions.moveUp')"
              @click="moveTrack(track, -1)"
            >
              <i class="fa-light fa-arrow-up" />
            </Btn>
            <Btn
              v-tooltip="t('actions.moveDown')"
              :size="BtnSizesEnum.SM"
              :disabled="moving || tracks.indexOf(track) === tracks.length - 1"
              :aria-label="t('actions.moveDown')"
              @click="moveTrack(track, 1)"
            >
              <i class="fa-light fa-arrow-down" />
            </Btn>
            <Btn
              v-tooltip="t('actions.edit')"
              :size="BtnSizesEnum.SM"
              :aria-label="t('actions.edit')"
              @click="openTrack(track)"
            >
              <i class="fa-light fa-pencil" />
            </Btn>
            <Btn
              v-tooltip="t('actions.delete')"
              :size="BtnSizesEnum.SM"
              :tone="BtnTonesEnum.DANGER"
              :aria-label="t('actions.delete')"
              @click="destroyTrack(track)"
            >
              <i class="fa-duotone fa-trash-alt" />
            </Btn>
          </BtnGroup>
        </div>

        <ol v-if="ranksOf(track).length" class="award-rows">
          <li
            v-for="(rank, index) in ranksOf(track)"
            :key="rank.id"
            class="award-row"
          >
            <span class="award-row__step">{{ index + 1 }}</span>
            <AwardMark class="award-row__mark" :award="rank" />
            <div class="award-row__text">
              <strong>{{ rank.name }}</strong>
              <small v-if="rank.description">{{ rank.description }}</small>
            </div>
            <BtnGroup>
              <Btn
                v-tooltip="t('fleetAwards.actions.lower')"
                :size="BtnSizesEnum.SM"
                :disabled="moving || index === 0"
                :aria-label="t('fleetAwards.actions.lower')"
                @click="moveAward(ranksOf(track), rank, -1)"
              >
                <i class="fa-light fa-arrow-up" />
              </Btn>
              <Btn
                v-tooltip="t('fleetAwards.actions.higher')"
                :size="BtnSizesEnum.SM"
                :disabled="moving || index === ranksOf(track).length - 1"
                :aria-label="t('fleetAwards.actions.higher')"
                @click="moveAward(ranksOf(track), rank, 1)"
              >
                <i class="fa-light fa-arrow-down" />
              </Btn>
              <Btn
                v-tooltip="t('actions.edit')"
                :size="BtnSizesEnum.SM"
                :aria-label="t('actions.edit')"
                @click="openAward({ award: rank })"
              >
                <i class="fa-light fa-pencil" />
              </Btn>
              <Btn
                v-tooltip="t('actions.delete')"
                :size="BtnSizesEnum.SM"
                :tone="BtnTonesEnum.DANGER"
                :aria-label="t('actions.delete')"
                @click="destroyAward(rank)"
              >
                <i class="fa-duotone fa-trash-alt" />
              </Btn>
            </BtnGroup>
          </li>
        </ol>

        <Btn
          :size="BtnSizesEnum.SM"
          @click="openAward({ kind: 'rank', trackId: track.id })"
        >
          <i class="fa-light fa-plus" />
          {{ t("fleetAwards.actions.new.rank") }}
        </Btn>
      </div>

      <Empty
        v-if="!tracks.length && !isLoading"
        :name="t('fleetAwards.labels.tracks')"
        inline
      />

      <Btn :size="BtnSizesEnum.SM" data-test="new-track" @click="openTrack()">
        <i class="fa-light fa-plus" />
        {{ t("fleetAwards.actions.newTrack") }}
      </Btn>
    </section>
  </div>
</template>

<style lang="scss" scoped>
.awards-settings__intro {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  gap: 12px;

  p {
    margin: 0;
    max-width: 65ch;
    color: var(--color-text-dim);
  }
}

.awards-settings__hint {
  margin: -4px 0 12px;
  color: var(--color-text-dim);
}

.award-rows {
  display: flex;
  flex-direction: column;
  gap: 8px;
  margin: 0 0 12px;
  padding: 0;
  list-style: none;
}

.award-row {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 12px;
  padding: 8px 12px;
  border: 1px solid var(--color-edge-soft);
  border-radius: 8px;
}

.award-row__step {
  width: 1.5em;
  font-variant-numeric: tabular-nums;
  color: var(--color-text-dim);
}

.award-row__mark {
  width: 1.8em;
  font-size: 1.3em;
  color: var(--color-primary);
}

.award-row__text {
  display: flex;
  flex: 1;
  flex-direction: column;
  min-width: 12em;

  small {
    color: var(--color-text-dim);
  }
}

.award-track {
  margin-bottom: 20px;
}

.award-track__head {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
  margin-bottom: 8px;
}
</style>
