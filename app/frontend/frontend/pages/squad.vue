<script lang="ts">
export default {
  name: "SquadPage",
};
</script>

<script lang="ts" setup>
import { useQueryClient } from "@tanstack/vue-query";
import Alert from "@/shared/components/base/Alert/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import Heading from "@/shared/components/base/Heading/index.vue";
import Loader from "@/shared/components/Loader/index.vue";
import Pill from "@/shared/components/base/Pill/index.vue";
import MetricsCard from "@/frontend/components/Models/MetricsCard/index.vue";
import SquadActivity from "@/frontend/components/Squad/Activity/index.vue";
import SquadJoinForm from "@/frontend/components/Squad/JoinForm/index.vue";
import SquadMemberCard from "@/frontend/components/Squad/MemberCard/index.vue";
import SquadSummary from "@/frontend/components/Squad/Summary/index.vue";
import { AlertVariantsEnum } from "@/shared/components/base/Alert/types";
import {
  BtnSizesEnum,
  BtnTonesEnum,
  BtnVariantsEnum,
} from "@/shared/components/base/Btn/types";
import { PillVariantsEnum } from "@/shared/components/base/Pill/types";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { useI18n } from "@/shared/composables/useI18n";
import { useSubscription } from "@/shared/composables/useSubscription";
import { useSessionStore } from "@/frontend/stores/session";
import { useSquadLive } from "@/frontend/composables/useSquadLive";
import {
  clock,
  memberState,
  needsHelp,
} from "@/frontend/components/Squad/format";
import copyText from "@/frontend/utils/CopyText";
import {
  getCurrentSquadQueryKey,
  useCreateSquad,
  useCurrentSquad,
  useJoinSquad,
  useLeaveSquad,
  type Squad,
} from "@/services/fyApi";
import { SquadStatusChannel } from "@/services/fyCable/channels/SquadStatusChannel";

const { t } = useI18n();

const { displayAlert, displaySuccess } = useAppNotifications();

const sessionStore = useSessionStore();

const selfId = () => sessionStore.currentUser?.id;

const queryClient = useQueryClient();

const { data, isLoading, refetch } = useCurrentSquad();

// A 204 arrives as an empty body.
const squad = computed<Squad | null>(() => data.value || null);

const setSquad = (value: Squad) => {
  queryClient.setQueryData(getCurrentSquadQueryKey(), value);
};

const { members, events, now, receive } = useSquadLive(squad, {
  selfId,
  onSelfLeft: () => void refetch(),
});

const code = computed(() => squad.value?.code);

const { subscribe } = useSubscription({
  channel: SquadStatusChannel,
  params: () => ({ code: code.value ?? "" }),
  enabled: computed(() => !!code.value),
  received: receive,
  // Nothing is replayed after a gap, so the page asks for the squad afresh.
  connected: (event) => {
    if (event.reconnect) void refetch();
  },
});

// Switching straight to another squad keeps the subscription enabled, so it
// has to be pointed at the new code by hand.
watch(code, (value, previous) => {
  if (value && previous) subscribe();
});

const createMutation = useCreateSquad();
const joinMutation = useJoinSquad();
const leaveMutation = useLeaveSquad();

const create = async () => {
  try {
    setSquad(await createMutation.mutateAsync());
  } catch {
    displayAlert({ text: t("squad.messages.createFailed") });
  }
};

const join = async (code: string) => {
  try {
    setSquad(await joinMutation.mutateAsync({ code }));
  } catch (error) {
    const status = (error as { response?: { status?: number } }).response
      ?.status;

    displayAlert({
      text:
        status === 404
          ? t("squad.messages.unknownCode")
          : t("squad.messages.joinFailed"),
    });
  }
};

const leave = async () => {
  if (!squad.value) return;

  try {
    await leaveMutation.mutateAsync({ code: squad.value.code });
    // Asked again rather than cleared in the cache: the query client ignores
    // an undefined value, and the server's 204 is what "no squad" looks like.
    await refetch();
  } catch {
    displayAlert({ text: t("squad.messages.leaveFailed") });
  }
};

const copyCode = () => {
  if (!squad.value) return;

  copyText(squad.value.code).then(
    () => displaySuccess({ text: t("squad.messages.copied") }),
    () => displayAlert({ text: t("squad.messages.copyFailed") }),
  );
};

// The viewer's own server, while their overlay shares a status.
const ownShard = computed(() => {
  const own = members.value.find((member) => member.user.id === selfId());

  return own?.status?.shard;
});

const incidents = computed(() =>
  members.value
    .map((member) => ({ member, state: memberState(member, now.value) }))
    .filter(({ state }) => needsHelp(state))
    .map(({ member, state }) => {
      const params = {
        username: member.user.username,
        location: member.status?.location?.displayName,
        since: clock(member.status?.since, now.value),
      };

      if (state === "dead") return t("squad.incident.dead", params);

      return params.location
        ? t("squad.incident.downedAt", params)
        : t("squad.incident.downed", params);
    }),
);
</script>

<template>
  <Loader v-if="isLoading" :loading="true" fixed />

  <div v-else-if="!squad" class="squad-start" data-test="squad-start">
    <Heading hero>{{ t("squad.title") }}</Heading>
    <p class="squad-start__intro">{{ t("squad.start.intro") }}</p>
    <div class="squad-start__options">
      <MetricsCard :title="t('squad.start.createTitle')">
        <p class="squad-hint">{{ t("squad.start.createHint") }}</p>
        <Btn
          :loading="createMutation.isPending.value"
          data-test="squad-create"
          @click="create"
        >
          <i class="fa-light fa-plus" aria-hidden="true" />
          {{ t("squad.start.create") }}
        </Btn>
      </MetricsCard>
      <MetricsCard :title="t('squad.join.title')">
        <p class="squad-hint">{{ t("squad.join.hint") }}</p>
        <SquadJoinForm :loading="joinMutation.isPending.value" @join="join" />
      </MetricsCard>
    </div>
  </div>

  <div v-else class="squad" data-test="squad">
    <Teleport to="#header-right">
      <Btn
        :size="BtnSizesEnum.MD"
        :aria-label="t('squad.copyCode')"
        mobile-icon-only
        data-test="squad-copy-code"
        @click="copyCode"
      >
        <i class="fa-light fa-copy" aria-hidden="true" />
        {{ t("squad.copyCode") }}
      </Btn>
      <Btn
        :size="BtnSizesEnum.MD"
        :variant="BtnVariantsEnum.GHOST"
        :tone="BtnTonesEnum.DANGER"
        :loading="leaveMutation.isPending.value"
        :aria-label="t('squad.leave')"
        mobile-icon-only
        data-test="squad-leave"
        @click="leave"
      >
        <i class="fa-light fa-right-from-bracket" aria-hidden="true" />
        {{ t("squad.leave") }}
      </Btn>
    </Teleport>

    <Heading hero>{{ t("squad.title") }}</Heading>
    <p class="squad__subline">
      {{ t("squad.joinCode") }}
      <b class="squad__code" data-test="squad-code">{{ squad.code }}</b>
      ·
      {{ t("squad.memberCount", { count: members.length }) }}
      <Pill :variant="PillVariantsEnum.NEUTRAL">
        {{ t("squad.live") }}
      </Pill>
    </p>

    <Alert
      v-if="incidents.length"
      :variant="AlertVariantsEnum.WARNING"
      icon="fa-duotone fa-triangle-exclamation"
      class="squad__incident"
      data-test="squad-incident"
    >
      {{ incidents.join(" ") }}
    </Alert>

    <SquadSummary :members="members" :now="now" class="squad__summary" />

    <div class="squad__layout">
      <div class="squad__members">
        <SquadMemberCard
          v-for="member in members"
          :key="member.user.id"
          :member="member"
          :now="now"
          :self="member.user.id === selfId()"
          :own-shard="ownShard"
        />
      </div>

      <div class="squad__side">
        <SquadActivity :events="events" />
        <MetricsCard :title="t('squad.sharing.title')" variant="slim">
          <p class="squad-hint">{{ t("squad.sharing.hint") }}</p>
        </MetricsCard>
        <MetricsCard :title="t('squad.join.another')" variant="slim">
          <SquadJoinForm :loading="joinMutation.isPending.value" @join="join" />
        </MetricsCard>
      </div>
    </div>
  </div>
</template>

<style lang="scss" scoped>
.squad__subline {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 6px;
  margin: 6px 0 16px;
  color: var(--color-text-dim, #959595);
}

.squad__code {
  color: var(--color-lifted, #eee);
  letter-spacing: 0.12em;
}

.squad__incident,
.squad__summary {
  margin-bottom: 16px;
}

.squad__layout {
  display: flex;
  flex-wrap: wrap;
  align-items: flex-start;
  gap: 16px;
}

.squad__members {
  display: grid;
  flex: 999 1 640px;
  grid-template-columns: repeat(auto-fill, minmax(300px, 1fr));
  gap: 16px;
  align-items: stretch;
  min-width: 0;
}

.squad__side {
  display: flex;
  flex: 1 1 320px;
  flex-direction: column;
  min-width: 0;
}

.squad-start__intro {
  max-width: 60ch;
  color: var(--color-text-dim, #959595);
}

.squad-start__options {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(300px, 1fr));
  gap: 16px;
  max-width: 900px;
}

.squad-hint {
  margin: 0 0 12px;
  color: var(--color-text-dim, #959595);
  font-size: 0.85rem;
}
</style>
