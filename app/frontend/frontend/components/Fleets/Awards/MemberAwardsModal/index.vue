<script lang="ts">
export default {
  name: "FleetMemberAwardsModal",
};
</script>

<script lang="ts" setup>
import Modal from "@/shared/components/AppModal/Inner/index.vue";
import BaseSelect from "@/shared/components/base/Select/index.vue";
import FormTextarea from "@/shared/components/base/FormTextarea/index.vue";
import FormDatePicker from "@/shared/components/base/FormDatePicker/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import Empty from "@/shared/components/Empty/index.vue";
import AwardMark from "@/frontend/components/Fleets/Awards/AwardMark/index.vue";
import { BtnSizesEnum, BtnTypesEnum } from "@/shared/components/base/Btn/types";
import { AppConfirmTonesEnum } from "@/shared/components/AppConfirm/types";
import { useI18n } from "@/shared/composables/useI18n";
import { useComlink } from "@/shared/composables/useComlink";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { validationErrorFrom } from "@/shared/utils/ApiErrors";
import { useFleetAwardOptions } from "@/frontend/composables/useFleetAwardOptions";
import {
  useFleetMemberAwards,
  useAwardFleetMember,
  useRevokeFleetMemberAward,
  type FleetMember,
  type FleetMembershipAward,
} from "@/services/fyApi";

type Props = {
  fleetSlug: string;
  member: FleetMember;
  canManage?: boolean;
};

const props = withDefaults(defineProps<Props>(), {
  canManage: false,
});

const { t, l } = useI18n();

const comlink = useComlink();

const { displaySuccess, displayAlert, displayConfirm } = useAppNotifications();

const {
  data,
  isLoading,
  refetch: refetchHeld,
} = useFleetMemberAwards(
  () => props.fleetSlug,
  () => props.member.username,
);

const held = computed<FleetMembershipAward[]>(() => data.value?.items ?? []);

const { awards, options, trackNames } = useFleetAwardOptions(
  () => props.fleetSlug,
  () => props.canManage,
);

const awardId = ref<string | undefined>();

const note = ref<string | undefined>();

const expiresOn = ref<string | undefined>();

const selected = computed(() =>
  awards.value.find((award) => award.id === awardId.value),
);

// Only a qualification expires; the field goes when it cannot apply.
watch(selected, (award) => {
  if (award?.kind !== "qualification") expiresOn.value = undefined;
});

const replaced = computed(() => {
  const award = selected.value;

  if (award?.kind !== "rank") return undefined;

  return held.value.find(
    (entry) =>
      entry.award.trackId === award.trackId && entry.award.id !== award.id,
  )?.award;
});

const kindLabel = (entry: FleetMembershipAward) =>
  entry.award.trackId
    ? (trackNames.value.get(entry.award.trackId) ??
      t("fleetAwards.labels.kinds.rank"))
    : t(`fleetAwards.labels.kinds.${entry.award.kind}`);

const changed = () => {
  void refetchHeld();
  comlink.emit("fleet-member-update");
};

const awardMutation = useAwardFleetMember();

const submitting = ref(false);

// The end of the chosen day where the officer is, so "expires on the 12th"
// still counts on the 12th.
const expiresAt = (date?: string) =>
  date ? new Date(`${date}T23:59:59`).toISOString() : null;

const give = async () => {
  if (!awardId.value) return;

  submitting.value = true;

  await awardMutation
    .mutateAsync({
      fleetSlug: props.fleetSlug,
      username: props.member.username,
      data: {
        awardId: awardId.value,
        note: note.value || null,
        expiresAt: expiresAt(expiresOn.value),
      },
    })
    .then(() => {
      displaySuccess({ text: t("fleetAwards.messages.give.success") });

      awardId.value = undefined;
      note.value = undefined;
      expiresOn.value = undefined;

      changed();
    })
    .catch((error) => {
      const { message } = validationErrorFrom(error);

      displayAlert({
        text: message || t("fleetAwards.messages.give.failure"),
      });
    })
    .finally(() => {
      submitting.value = false;
    });
};

const revokeMutation = useRevokeFleetMemberAward();

const revoke = (entry: FleetMembershipAward) => {
  displayConfirm({
    tone: AppConfirmTonesEnum.DANGER,
    text: t("fleetAwards.messages.revoke.confirm", { name: entry.award.name }),
    onConfirm: async () => {
      await revokeMutation
        .mutateAsync({
          fleetSlug: props.fleetSlug,
          username: props.member.username,
          id: entry.id,
        })
        .then(() => {
          displaySuccess({ text: t("fleetAwards.messages.revoke.success") });
          changed();
        })
        .catch(() => {
          displayAlert({ text: t("fleetAwards.messages.revoke.failure") });
        });
    },
  });
};
</script>

<template>
  <Modal
    :title="
      t('fleetAwards.headlines.memberAwards', {
        name: member.nickname || member.username,
      })
    "
  >
    <ul v-if="held.length" class="held-awards">
      <li
        v-for="entry in held"
        :key="entry.id"
        class="held-award"
        :class="{ 'held-award--expired': entry.expired }"
        :data-test="`held-award-${entry.award.id}`"
      >
        <AwardMark
          class="held-award__mark"
          :award="entry.award"
          :muted="entry.expired"
        />
        <div class="held-award__body">
          <div class="held-award__name">
            {{ entry.award.name }}
            <small>{{ kindLabel(entry) }}</small>
          </div>
          <p v-if="entry.note" class="held-award__note">{{ entry.note }}</p>
          <div class="held-award__meta">
            <span v-tooltip="l(entry.awardedAt)">
              {{ l(entry.awardedAt, "datetime.formats.short") }}
            </span>
            <span v-if="entry.awardedBy">
              {{
                t("fleetAwards.labels.awardedBy", {
                  username: entry.awardedBy.username,
                })
              }}
            </span>
            <span v-if="entry.expiresAt">
              {{
                entry.expired
                  ? t("fleetAwards.labels.expiredOn", {
                      date: l(entry.expiresAt, "datetime.formats.short"),
                    })
                  : t("fleetAwards.labels.expiresOn", {
                      date: l(entry.expiresAt, "datetime.formats.short"),
                    })
              }}
            </span>
          </div>
        </div>
        <Btn
          v-if="canManage"
          v-tooltip="t('fleetAwards.actions.revoke')"
          :size="BtnSizesEnum.SM"
          :aria-label="t('fleetAwards.actions.revoke')"
          @click="revoke(entry)"
        >
          <i class="fa-light fa-times" />
        </Btn>
      </li>
    </ul>
    <Empty
      v-else-if="!isLoading"
      :name="t('fleetAwards.labels.title')"
      inline
    />

    <form
      v-if="canManage"
      :id="`fleet-member-awards-${member.id}`"
      class="give-award"
      @submit.prevent="give"
    >
      <BaseSelect
        v-model="awardId"
        name="award"
        :options="options"
        :label="t('fleetAwards.labels.award')"
        :searchable="true"
        :unsorted="true"
      />
      <p v-if="replaced" class="give-award__hint">
        {{ t("fleetAwards.labels.replacesRank", { name: replaced.name }) }}
      </p>
      <FormDatePicker
        v-if="selected?.kind === 'qualification'"
        v-model="expiresOn"
        name="expires-on"
        :label="t('fleetAwards.labels.expires')"
        :min-date="new Date()"
      />
      <FormTextarea
        v-model="note"
        name="note"
        :label="t('fleetAwards.labels.note')"
        :maxlength="1000"
      />
    </form>

    <template v-if="canManage" #footer>
      <Btn
        :type="BtnTypesEnum.SUBMIT"
        :form="`fleet-member-awards-${member.id}`"
        :disabled="!awardId"
        :loading="submitting"
      >
        {{ t("fleetAwards.actions.give") }}
      </Btn>
    </template>
  </Modal>
</template>

<style lang="scss" scoped>
.held-awards {
  display: flex;
  flex-direction: column;
  gap: 12px;
  margin: 0 0 20px;
  padding: 0;
  list-style: none;
}

.held-award {
  display: flex;
  align-items: flex-start;
  gap: 12px;
}

.held-award__mark {
  font-size: 1.5em;
  width: 1.6em;
  flex: none;
}

.held-award__body {
  flex: 1;
  min-width: 0;
}

.held-award__name small {
  margin-left: 6px;
  color: var(--color-text-dim);
}

.held-award--expired .held-award__name {
  color: var(--color-text-dim);
}

.held-award__note {
  margin: 2px 0 0;
  white-space: pre-line;
}

.held-award__meta {
  display: flex;
  flex-wrap: wrap;
  gap: 4px 12px;
  font-size: 0.85em;
  color: var(--color-text-dim);
}

.give-award__hint {
  margin: -6px 0 10px;
  font-size: 0.85em;
  color: var(--color-text-dim);
}
</style>
