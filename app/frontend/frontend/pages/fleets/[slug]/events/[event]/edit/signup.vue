<script lang="ts">
export default {
  name: "FleetEventEditSignupPage",
};
</script>

<script lang="ts" setup>
import LocationInput from "@/shared/components/LocationInput/index.vue";
import { useForm, type SubmissionHandler } from "vee-validate";
import Heading from "@/shared/components/base/Heading/index.vue";
import { HeadingLevelEnum } from "@/shared/components/base/Heading/types";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import FormCheckbox from "@/shared/components/base/FormCheckbox/index.vue";
import BaseSelect from "@/shared/components/base/Select/index.vue";
import SquadronSelect from "@/frontend/components/Fleets/Squadrons/SquadronSelect/index.vue";
import DiscordRoleSelect from "@/frontend/components/Fleets/DiscordRoleSelect/index.vue";
import { useSquadronVisibility } from "@/frontend/composables/useSquadronVisibility";
import { InputTypesEnum } from "@/shared/components/base/FormInput/types";
import EventEditFormShell from "@/frontend/components/Fleets/Events/EventEditFormShell/index.vue";
import {
  type Fleet,
  type FilterOption,
  type FleetEventExtended,
  type FleetEventUpdateInput,
  FeatureFlagName,
  FleetEventDiscordPingEnum,
  FleetEventVisibilityEnum,
  useFleetMembership as useFleetMembershipQuery,
} from "@/services/fyApi";
import { useI18n } from "@/shared/composables/useI18n";
import { useFeatures } from "@/frontend/composables/useFeatures";

type Props = {
  fleet: Fleet;
  event: FleetEventExtended;
};

const props = defineProps<Props>();

const { t } = useI18n();

const { isFleetFeatureEnabled } = useFeatures();

const taskForcesEnabled = computed(() =>
  isFleetFeatureEnabled(props.fleet, FeatureFlagName.FLEET_TASK_FORCES),
);

const { data: membership } = useFleetMembershipQuery(
  computed(() => props.fleet.slug),
);

// Pinging a role reaches the whole Discord server, so it is aimed only by
// whoever runs the fleet's events or its Discord settings; anybody else's
// events follow the fleet's default.
const canSetPings = computed(
  () =>
    props.event.discordConfigured &&
    !!membership.value?.capabilities?.setEventDiscordPings,
);

const { defineField, handleSubmit, meta, setErrors } =
  useForm<FleetEventUpdateInput>({
    initialValues: {
      location: props.event.location ?? "",
      meetupLocation: props.event.meetupLocation ?? "",
      locationId: props.event.linkedLocation?.id ?? null,
      meetupLocationId: props.event.linkedMeetupLocation?.id ?? null,
      visibility: props.event.visibility,
      fleetSquadronIds: (props.event.fleetSquadrons ?? []).map(
        (squadron) => squadron.id,
      ),
      maxAttendees: props.event.maxAttendees ?? null,
      autoLockEnabled: props.event.autoLockEnabled ?? true,
      autoLockMinutesBefore: props.event.autoLockMinutesBefore ?? 60,
      taskForceOwnersAttend: props.event.taskForceOwnersAttend ?? true,
      discordPublishPing: props.event.discordPublishPing,
      discordPublishPingRoleId: props.event.discordPublishPingRoleId ?? null,
      discordReminderPing: props.event.discordReminderPing,
      discordReminderPingRoleId: props.event.discordReminderPingRoleId ?? null,
    },
  });

const [location] = defineField("location");
const [meetupLocation] = defineField("meetupLocation");
const [locationId] = defineField("locationId");
const [meetupLocationId] = defineField("meetupLocationId");
const [visibility, visibilityProps] = defineField("visibility");
const [fleetSquadronIds] = defineField("fleetSquadronIds");
const [maxAttendees, maxAttendeesProps] = defineField("maxAttendees");

// The squadron list is the other half of the squadron visibility, so it is
// only asked for when that is what is chosen.
const restrictedToSquadrons = computed(() => visibility.value === "squadron");
const [autoLockEnabled] = defineField("autoLockEnabled");
const [taskForceOwnersAttend] = defineField("taskForceOwnersAttend");
const [autoLockMinutesBefore, autoLockMinutesBeforeProps] = defineField(
  "autoLockMinutesBefore",
);

const [discordPublishPing] = defineField("discordPublishPing");
const [discordPublishPingRoleId] = defineField("discordPublishPingRoleId");
const [discordReminderPing] = defineField("discordReminderPing");
const [discordReminderPingRoleId] = defineField("discordReminderPingRoleId");

const pingOptions = computed<FilterOption[]>(() =>
  Object.values(FleetEventDiscordPingEnum).map((value) => ({
    value,
    label: t(`labels.fleets.events.discordPings.${value}`),
  })),
);

const { withSquadronChoice } = useSquadronVisibility(
  () => props.fleet,
  "squadron",
  visibility,
);

const visibilityOptions = computed<FilterOption[]>(() =>
  withSquadronChoice(
    Object.values(FleetEventVisibilityEnum).map((value) => ({
      value,
      label: t(`labels.fleets.events.visibilities.${value}`),
    })),
  ),
);

// Left out of the request for anybody who may not aim them: an undefined key
// is dropped from the body, so the event keeps what it has.
const pingValues = (values: FleetEventUpdateInput) => {
  if (!canSetPings.value) {
    return {
      discordPublishPing: undefined,
      discordPublishPingRoleId: undefined,
      discordReminderPing: undefined,
      discordReminderPingRoleId: undefined,
    };
  }

  const ownRole = (
    mode: FleetEventDiscordPingEnum | undefined,
    roleId: string | null | undefined,
  ) => (mode === FleetEventDiscordPingEnum.ROLE ? roleId || null : null);

  return {
    discordPublishPing: values.discordPublishPing,
    discordPublishPingRoleId: ownRole(
      values.discordPublishPing,
      values.discordPublishPingRoleId,
    ),
    discordReminderPing: values.discordReminderPing,
    discordReminderPingRoleId: ownRole(
      values.discordReminderPing,
      values.discordReminderPingRoleId,
    ),
  };
};

const wrapHandleSubmit = (cb: SubmissionHandler<FleetEventUpdateInput>) =>
  handleSubmit((values, ctx) =>
    cb(
      {
        ...values,
        ...pingValues(values),
        // `null`, not `undefined`: an emptied field is an instruction to clear
        // it, and a dropped key leaves the stored value in place.
        location: values.location || null,
        meetupLocation: values.meetupLocation || null,
        locationId: values.locationId ?? null,
        meetupLocationId: values.meetupLocationId ?? null,
        maxAttendees: values.maxAttendees ? Number(values.maxAttendees) : null,
        // Cleared when the visibility is not the squadron one, so switching
        // away does not leave a restriction the form no longer shows.
        fleetSquadronIds: restrictedToSquadrons.value
          ? (values.fleetSquadronIds ?? [])
          : [],
        // Kept while the lock is off, so turning it back on restores the window.
        autoLockMinutesBefore: Number(values.autoLockMinutesBefore || 60),
      } as never,
      ctx,
    ),
  );
</script>

<template>
  <Heading hero>{{ t("headlines.fleets.events.editSignup") }}</Heading>
  <EventEditFormShell
    :fleet="fleet"
    :event="event"
    :handle-submit="wrapHandleSubmit"
    :meta="meta"
    :set-errors="setErrors"
    form-id="fleet-event-edit-signup"
  >
    <div class="row">
      <div class="col-12 col-md-6">
        <LocationInput
          v-model="location"
          v-model:location-id="locationId"
          :linked="event.linkedLocation"
          name="location"
          :label="t('labels.fleets.events.location')"
        />
      </div>
      <div class="col-12 col-md-6">
        <LocationInput
          v-model="meetupLocation"
          v-model:location-id="meetupLocationId"
          :linked="event.linkedMeetupLocation"
          name="meetupLocation"
          :label="t('labels.fleets.events.meetupLocation')"
        />
      </div>
    </div>

    <div class="row">
      <div class="col-12 col-md-6">
        <BaseSelect
          v-model="visibility"
          v-bind="visibilityProps"
          :options="visibilityOptions"
          :label="t('labels.fleets.events.visibility')"
          name="visibility"
          :searchable="false"
        />
      </div>
      <div v-if="restrictedToSquadrons" class="col-12 col-md-6">
        <SquadronSelect
          v-model="fleetSquadronIds"
          :fleet="fleet"
          :assigned="props.event.fleetSquadrons"
          warn-without-discord-channel
        />
      </div>
      <div class="col-12 col-md-6">
        <FormInput
          v-model="maxAttendees"
          v-bind="maxAttendeesProps"
          name="maxAttendees"
          :type="InputTypesEnum.NUMBER"
          :label="t('labels.fleets.events.maxAttendees')"
        />
      </div>
    </div>

    <div class="row">
      <div class="col-12 col-md-6">
        <FormCheckbox
          v-model="autoLockEnabled"
          name="autoLockEnabled"
          :label="t('labels.fleets.events.autoLockEnabled')"
          align-with-fields
        />
      </div>
      <div v-if="autoLockEnabled" class="col-12 col-md-6">
        <FormInput
          v-model="autoLockMinutesBefore"
          v-bind="autoLockMinutesBeforeProps"
          name="autoLockMinutesBefore"
          :type="InputTypesEnum.NUMBER"
          :label="t('labels.fleets.events.autoLockMinutesBefore')"
        />
      </div>
    </div>

    <div v-if="canSetPings" data-test="event-discord-pings">
      <Heading :level="HeadingLevelEnum.H2" mt>
        {{ t("labels.fleets.events.discordPingsHeading") }}
      </Heading>
      <p class="text-muted small">
        {{ t("labels.fleets.events.discordPingsHint") }}
      </p>
      <div class="row">
        <div class="col-12 col-md-6">
          <BaseSelect
            v-model="discordPublishPing"
            :options="pingOptions"
            name="discordPublishPing"
            :label="t('labels.fleets.events.discordPublishPing')"
            :info="t('labels.fleets.events.discordPublishPingHint')"
            :searchable="false"
            unsorted
          />
          <DiscordRoleSelect
            v-if="discordPublishPing === FleetEventDiscordPingEnum.ROLE"
            v-model="discordPublishPingRoleId"
            :fleet-slug="fleet.slug"
            name="discordPublishPingRoleId"
            :label="t('labels.fleets.events.discordPingRole')"
          />
        </div>
        <div class="col-12 col-md-6">
          <BaseSelect
            v-model="discordReminderPing"
            :options="pingOptions"
            name="discordReminderPing"
            :label="t('labels.fleets.events.discordReminderPing')"
            :info="t('labels.fleets.events.discordReminderPingHint')"
            :searchable="false"
            unsorted
          />
          <DiscordRoleSelect
            v-if="discordReminderPing === FleetEventDiscordPingEnum.ROLE"
            v-model="discordReminderPingRoleId"
            :fleet-slug="fleet.slug"
            name="discordReminderPingRoleId"
            :label="t('labels.fleets.events.discordPingRole')"
          />
        </div>
      </div>
    </div>

    <div v-if="taskForcesEnabled" class="row">
      <div class="col-12">
        <FormCheckbox
          v-model="taskForceOwnersAttend"
          name="taskForceOwnersAttend"
          :label="t('labels.fleets.events.taskForceOwnersAttend')"
          :info="t('labels.fleets.events.taskForceOwnersAttendHint')"
          data-test="event-task-force-owners-attend"
        />
      </div>
    </div>
  </EventEditFormShell>
</template>
