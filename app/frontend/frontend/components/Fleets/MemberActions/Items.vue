<script lang="ts">
export default {
  name: "FleetMemberActionItems",
};
</script>

<script lang="ts" setup>
import Btn from "@/shared/components/base/Btn/index.vue";
import { BtnTonesEnum } from "@/shared/components/base/Btn/types";
import { useSessionStore } from "@/frontend/stores/session";
import { useI18n } from "@/shared/composables/useI18n";
import { useComlink } from "@/shared/composables/useComlink";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { storeToRefs } from "pinia";
import type {
  FleetMember,
  FleetMembershipCapabilities,
} from "@/services/fyApi";
import {
  useDestroyFleetMember as useDestroyFleetMemberMutation,
  useDemoteFleetMember as useDemoteFleetMemberMutation,
  usePromoteFleetMember as usePromoteFleetMemberMutation,
  useAcceptFleetMember as useAcceptFleetMemberMutation,
  useDeclineFleetMember as useDeclineFleetMemberMutation,
} from "@/services/fyApi";
import { AppConfirmTonesEnum } from "@/shared/components/AppConfirm/types";

type Props = {
  member: FleetMember;
  capabilities?: FleetMembershipCapabilities;
  withLabels?: boolean;
};

const props = withDefaults(defineProps<Props>(), {
  withLabels: false,
});

const { t } = useI18n();

const comlink = useComlink();

const { displaySuccess, displayAlert, displayConfirm } = useAppNotifications();

const route = useRoute();

const sessionStore = useSessionStore();

const { currentUser } = storeToRefs(sessionStore);

const deleting = ref(false);

const updating = ref(false);

const canUpdateMembers = computed(() => {
  if (props.member && currentUser?.value) {
    return (
      (props.capabilities?.updateMembers ?? false) &&
      props.member.username !== currentUser.value.username
    );
  }

  return false;
});

// The server answers per row: it depends on the reader's rank as well as the
// member's, which the client does not know.
const canPromote = computed(() => props.member.canPromote ?? false);

const canDemote = computed(() => props.member.canDemote ?? false);

// Unlike promote/demote, this is not self-excluded: the server lets anyone with
// membership-update access set a nickname, their own included.
const canUpdateNickname = computed(
  () => props.capabilities?.updateMembers ?? false,
);

const openNicknameModal = () => {
  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/Fleets/MemberNicknameModal/index.vue"),
    props: {
      fleetSlug: String(route.params.slug),
      member: props.member,
    },
  });
};

// The roster leaves `awards` out entirely while the fleet does not use them.
const showAwards = computed(
  () => props.member.status === "accepted" && props.member.awards !== undefined,
);

const openAwardsModal = () => {
  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/Fleets/Awards/MemberAwardsModal/index.vue"),
    props: {
      fleetSlug: String(route.params.slug),
      member: props.member,
      canManage: props.capabilities?.manageAwards ?? false,
    },
  });
};

const canDeleteMembers = computed(() => {
  if (props.member && currentUser?.value) {
    return (
      (props.capabilities?.destroyMembers ?? false) &&
      props.member.username !== currentUser.value.username
    );
  }

  return false;
});

const destroyMutation = useDestroyFleetMemberMutation();

const removeMember = async () => {
  deleting.value = true;

  displayConfirm({
    tone: AppConfirmTonesEnum.DANGER,
    text: t("messages.confirm.fleet.members.destroy"),
    onConfirm: async () => {
      await destroyMutation
        .mutateAsync({
          fleetSlug: String(route.params.slug),
          username: props.member.username,
        })
        .then(() => {
          comlink.emit("fleet-member-update");

          displaySuccess({
            text: t("messages.fleet.members.destroy.success"),
          });
        })
        .catch((error) => {
          console.error(error);

          displayAlert({
            text: t("messages.fleet.members.destroy.failure"),
          });
        })
        .finally(() => {
          deleting.value = false;
        });
    },
    onClose: () => {
      deleting.value = false;
    },
  });
};

const demoteMutation = useDemoteFleetMemberMutation();

const demoteMember = async () => {
  updating.value = true;

  await demoteMutation
    .mutateAsync({
      fleetSlug: String(route.params.slug),
      username: props.member.username,
    })
    .then(() => {
      comlink.emit("fleet-member-update");

      displaySuccess({
        text: t("messages.fleet.members.demote.success"),
      });
    })
    .catch((error) => {
      console.error(error);

      displayAlert({
        text: t("messages.fleet.members.demote.failure"),
      });
    })
    .finally(() => {
      updating.value = false;
    });
};

const promoteMutation = usePromoteFleetMemberMutation();

const promoteMember = async () => {
  updating.value = true;

  await promoteMutation
    .mutateAsync({
      fleetSlug: String(route.params.slug),
      username: props.member.username,
    })
    .then(() => {
      comlink.emit("fleet-member-update");

      displaySuccess({
        text: t("messages.fleet.members.promote.success"),
      });
    })
    .catch((error) => {
      console.error(error);

      displayAlert({
        text: t("messages.fleet.members.promote.failure"),
      });
    })
    .finally(() => {
      updating.value = false;
    });
};

const acceptMutation = useAcceptFleetMemberMutation();

const acceptRequest = async () => {
  updating.value = true;

  await acceptMutation
    .mutateAsync({
      fleetSlug: String(route.params.slug),
      username: props.member.username,
    })
    .then(() => {
      comlink.emit("fleet-member-update");

      displaySuccess({
        text: t("messages.fleet.members.accept.success"),
      });
    })
    .catch((error) => {
      console.error(error);

      displayAlert({
        text: t("messages.fleet.members.accept.failure"),
      });
    })
    .finally(() => {
      updating.value = false;
    });
};

const declineMutation = useDeclineFleetMemberMutation();

const declineRequest = async () => {
  updating.value = true;

  await declineMutation
    .mutateAsync({
      fleetSlug: String(route.params.slug),
      username: props.member.username,
    })
    .then(() => {
      comlink.emit("fleet-member-update");

      displaySuccess({
        text: t("messages.fleet.members.decline.success"),
      });
    })
    .catch((error) => {
      console.error(error);

      displayAlert({
        text: t("messages.fleet.members.decline.failure"),
      });
    })
    .finally(() => {
      updating.value = false;
    });
};
</script>

<template>
  <Btn
    v-if="member.status === 'requested'"
    v-tooltip="canUpdateMembers && t('actions.fleet.members.accept')"
    :disabled="!canUpdateMembers || updating"
    @click="acceptRequest"
  >
    <i class="fa-light fa-check" />
    <span v-if="withLabels">{{ t("actions.fleet.members.accept") }}</span>
  </Btn>
  <Btn
    v-if="member.status === 'requested'"
    v-tooltip="canUpdateMembers && t('actions.fleet.members.decline')"
    :disabled="!canUpdateMembers || updating"
    @click="declineRequest"
  >
    <i class="fa-light fa-times" />
    <span v-if="withLabels">{{ t("actions.fleet.members.decline") }}</span>
  </Btn>
  <Btn
    v-if="member.fleetRole?.slug !== 'admin' && member.status === 'accepted'"
    v-tooltip="canPromote && t('actions.fleet.members.promote')"
    :disabled="!canPromote || updating"
    @click="promoteMember"
  >
    <i class="fa-light fa-chevron-up" />
    <span v-if="withLabels">{{ t("actions.fleet.members.promote") }}</span>
  </Btn>
  <Btn
    v-if="member.fleetRole?.slug !== 'member' && member.status === 'accepted'"
    v-tooltip="canDemote && t('actions.fleet.members.demote')"
    :disabled="!canDemote || updating"
    @click="demoteMember"
  >
    <i class="fa-light fa-chevron-down" />
    <span v-if="withLabels">{{ t("actions.fleet.members.demote") }}</span>
  </Btn>
  <Btn
    v-if="member.status === 'accepted'"
    v-tooltip="canUpdateNickname && t('actions.fleet.members.editNickname')"
    :disabled="!canUpdateNickname || updating"
    @click="openNicknameModal"
  >
    <i class="fa-light fa-signature" />
    <span v-if="withLabels">{{ t("actions.fleet.members.editNickname") }}</span>
  </Btn>
  <Btn
    v-if="showAwards"
    v-tooltip="t('fleetAwards.actions.open')"
    :data-test="`member-awards-${member.username}`"
    @click="openAwardsModal"
  >
    <i class="fa-light fa-medal" />
    <span v-if="withLabels">{{ t("fleetAwards.actions.open") }}</span>
  </Btn>
  <Btn
    v-tooltip="canDeleteMembers && t('actions.fleet.members.remove')"
    :disabled="!canDeleteMembers || deleting"
    @click="removeMember"
    :tone="BtnTonesEnum.DANGER"
  >
    <i class="fa-duotone fa-trash-alt" />
    <span v-if="withLabels">{{ t("actions.fleet.members.remove") }}</span>
  </Btn>
</template>
