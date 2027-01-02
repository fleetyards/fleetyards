<script lang="ts">
export default {
  name: "FleetEventAdminActions",
};
</script>

<script lang="ts" setup>
import Btn from "@/shared/components/base/Btn/index.vue";
import BtnGroup from "@/shared/components/base/BtnGroup/index.vue";
import BtnDropdown from "@/shared/components/base/BtnDropdown/index.vue";
import { BtnSizesEnum } from "@/shared/components/base/Btn/types";
import {
  type Fleet,
  type FleetEventExtended,
  usePublishFleetEvent,
  useLockFleetEventSignups,
  useUnlockFleetEventSignups,
  useStartFleetEvent,
  useCompleteFleetEvent,
  useCancelFleetEvent,
  useUnarchiveFleetEvent,
  useSyncFleetEventToDiscord,
  useDestroyFleetEvent,
} from "@/services/fyApi";
import { useI18n } from "@/shared/composables/useI18n";
import { standardErrorFrom } from "@/shared/utils/ApiErrors";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { useComlink } from "@/shared/composables/useComlink";
import { checkAccess } from "@/shared/utils/Access";
import { useRouter } from "vue-router";
import { AppConfirmTonesEnum } from "@/shared/components/AppConfirm/types";

type Props = {
  fleet: Fleet;
  event: FleetEventExtended;
  resourceAccess?: string[];
};

const props = defineProps<Props>();

const { t, tExists } = useI18n();
const { displaySuccess, displayAlert, displayConfirm } = useAppNotifications();
const comlink = useComlink();
const router = useRouter();

const canManage = computed(() =>
  checkAccess(props.resourceAccess, [
    "fleet:manage",
    "fleet:events:manage",
    "fleet:events:update",
  ]),
);

const canDelete = computed(() =>
  checkAccess(props.resourceAccess, [
    "fleet:manage",
    "fleet:events:manage",
    "fleet:events:delete",
  ]),
);

const viewerEventRole = computed(
  () =>
    (props.event as { viewerEventRole?: string | null }).viewerEventRole ??
    null,
);

// Mirrors FleetEventPolicy#update?, which admits the creator and per-event
// admins on top of fleet-level access.
const canUpdate = computed(
  () =>
    canManage.value ||
    ["creator", "admin"].includes(viewerEventRole.value ?? ""),
);

// manage_admins? is narrower than update?: the creator, or someone who manages
// the fleet or its events — fleet:events:update alone is not enough.
const canManageAdmins = computed(
  () =>
    viewerEventRole.value === "creator" ||
    checkAccess(props.resourceAccess, ["fleet:manage", "fleet:events:manage"]),
);

const publishMutation = usePublishFleetEvent();
const lockMutation = useLockFleetEventSignups();
const unlockMutation = useUnlockFleetEventSignups();
const startMutation = useStartFleetEvent();
const completeMutation = useCompleteFleetEvent();
const cancelMutation = useCancelFleetEvent();
const unarchiveMutation = useUnarchiveFleetEvent();
const syncDiscordMutation = useSyncFleetEventToDiscord();
const destroyMutation = useDestroyFleetEvent();

const status = computed(() => props.event.status);
const archived = computed(() => props.event.archived);

// An event nobody has published. Deleting one removes it rather than archiving
// an event the fleet was never offered, so the wording has to follow.
const draft = computed(() => props.event.status === "draft");

// Whether the delete really deletes, as opposed to archiving first.
const removes = computed(() => archived.value || draft.value);
const discordConfigured = computed(() => !!props.event.discordConfigured);

const transition = async (
  action: string,
  mutation: {
    mutateAsync: (args: {
      fleetSlug: string;
      slug: string;
    }) => Promise<unknown>;
  },
) => {
  try {
    await mutation.mutateAsync({
      fleetSlug: props.fleet.slug,
      slug: props.event.slug,
    });
    displaySuccess({ text: t(`messages.fleets.event.${action}.success`) });
    comlink.emit("fleet-event-updated");
  } catch (error) {
    // A refusal the fleet can fix itself, like a Discord permission, gets its
    // own message where there is one.
    const { code } = standardErrorFrom(error);
    const specific = `messages.fleets.event.${action}.${code}`;

    displayAlert({
      text: t(
        code && tExists(specific)
          ? specific
          : `messages.fleets.event.${action}.failure`,
      ),
    });
  }
};

const publish = () => transition("publish", publishMutation as never);

// Read on click rather than computed: the start can pass while the page is
// open. A series is announced from its next occurrence, so its own start may
// well be over.
const handlePublish = () => {
  const startPassed =
    !props.event.recurring && new Date(props.event.startsAt) <= new Date();

  if (!startPassed) return publish();

  displayConfirm({
    title: t("messages.fleets.event.publish.confirmPastTitle"),
    text: t("messages.fleets.event.publish.confirmPast"),
    confirmText: t("actions.fleets.events.publishAnyway"),
    tone: AppConfirmTonesEnum.WARNING,
    onConfirm: publish,
  });
};

const handleCancel = () => {
  displayConfirm({
    text: t("messages.fleets.event.cancel.confirm"),
    confirmText: t("actions.fleets.events.cancel"),
    onConfirm: () => transition("cancel", cancelMutation as never),
  });
};

const performDestroy = async () => {
  const wasArchived = removes.value;
  try {
    await destroyMutation.mutateAsync({
      fleetSlug: props.fleet.slug,
      slug: props.event.slug,
    });
    displaySuccess({
      text: wasArchived
        ? t("messages.fleets.event.destroy.success")
        : t("messages.fleets.event.archive.success"),
    });
    if (wasArchived) {
      void router.push({
        name: "fleet-events",
        params: { slug: props.fleet.slug },
      });
    } else {
      comlink.emit("fleet-event-updated");
    }
  } catch {
    displayAlert({
      text: wasArchived
        ? t("messages.fleets.event.destroy.failure")
        : t("messages.fleets.event.archive.failure"),
    });
  }
};

const handleDestroy = () => {
  displayConfirm({
    text: removes.value
      ? t("messages.fleets.event.destroy.confirm")
      : t("messages.fleets.event.archive.confirm"),
    confirmText: removes.value
      ? t("actions.fleets.events.destroy")
      : t("actions.fleets.events.archive"),
    tone: removes.value ? AppConfirmTonesEnum.DANGER : undefined,
    onConfirm: performDestroy,
  });
};

const goToEdit = () => {
  void router.push({
    name: "fleet-event-edit",
    params: { slug: props.fleet.slug, event: props.event.slug },
  });
};

const openAdminsModal = () => {
  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/Fleets/Events/EventAdminsModal/index.vue"),
    props: {
      fleet: props.fleet,
      event: props.event,
    },
  });
};
</script>

<template>
  <Teleport to="#header-right">
    <Btn
      v-if="!archived && status === 'draft'"
      :size="BtnSizesEnum.MD"
      :aria-label="t('actions.fleets.events.publish')"
      :loading="publishMutation.isPending.value"
      data-test="publish-event"
      mobile-icon-only
      @click="handlePublish"
    >
      <i class="fa-duotone fa-paper-plane" />
      {{ t("actions.fleets.events.publish") }}
    </Btn>
  </Teleport>
  <BtnGroup>
    <Btn v-if="canUpdate" :size="BtnSizesEnum.SM" @click="goToEdit">
      <i class="fa-light fa-pen" />
      <span>{{ t("actions.fleets.events.edit") }}</span>
    </Btn>
    <BtnDropdown :size="BtnSizesEnum.SM">
      <Btn
        v-if="archived && canDelete"
        :size="BtnSizesEnum.SM"
        :loading="unarchiveMutation.isPending.value"
        @click="transition('unarchive', unarchiveMutation as never)"
      >
        <i class="fa-light fa-box-open" />
        <span>{{ t("actions.fleets.events.unarchive") }}</span>
      </Btn>
      <Btn
        v-if="!archived && status === 'open'"
        :size="BtnSizesEnum.SM"
        :loading="lockMutation.isPending.value"
        @click="transition('lockSignups', lockMutation as never)"
      >
        <i class="fa-light fa-lock" />
        <span>{{ t("actions.fleets.events.lockSignups") }}</span>
      </Btn>
      <Btn
        v-if="!archived && status === 'locked'"
        :size="BtnSizesEnum.SM"
        :loading="unlockMutation.isPending.value"
        @click="transition('unlockSignups', unlockMutation as never)"
      >
        <i class="fa-light fa-lock-open" />
        <span>{{ t("actions.fleets.events.unlockSignups") }}</span>
      </Btn>
      <Btn
        v-if="!archived && (status === 'open' || status === 'locked')"
        :size="BtnSizesEnum.SM"
        :loading="startMutation.isPending.value"
        @click="transition('start', startMutation as never)"
      >
        <i class="fa-light fa-play" />
        <span>{{ t("actions.fleets.events.start") }}</span>
      </Btn>
      <Btn
        v-if="!archived && status === 'active'"
        :size="BtnSizesEnum.SM"
        :loading="completeMutation.isPending.value"
        @click="transition('complete', completeMutation as never)"
      >
        <i class="fa-light fa-flag-checkered" />
        <span>{{ t("actions.fleets.events.complete") }}</span>
      </Btn>
      <Btn
        v-if="!archived && discordConfigured"
        :size="BtnSizesEnum.SM"
        :loading="syncDiscordMutation.isPending.value"
        @click="transition('syncToDiscord', syncDiscordMutation as never)"
      >
        <i class="fa-brands fa-discord" />
        <span>{{ t("actions.fleets.events.syncToDiscord") }}</span>
      </Btn>
      <Btn
        v-if="canManageAdmins"
        :size="BtnSizesEnum.SM"
        @click="openAdminsModal"
      >
        <i class="fa-light fa-user-shield" />
        <span>{{ t("actions.fleets.events.manageEventTeam") }}</span>
      </Btn>
      <Btn
        v-if="
          !archived && ['draft', 'open', 'locked', 'active'].includes(status)
        "
        :size="BtnSizesEnum.SM"
        tone="danger"
        :loading="cancelMutation.isPending.value"
        @click="handleCancel"
      >
        <i class="fa-light fa-ban" />
        <span>{{ t("actions.fleets.events.cancel") }}</span>
      </Btn>
      <Btn
        v-if="canDelete"
        :size="BtnSizesEnum.SM"
        tone="danger"
        @click="handleDestroy"
      >
        <i class="fa-light fa-trash" />
        <span>{{
          removes
            ? t("actions.fleets.events.destroy")
            : t("actions.fleets.events.archive")
        }}</span>
      </Btn>
    </BtnDropdown>
  </BtnGroup>
</template>
