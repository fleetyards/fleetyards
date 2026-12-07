<script lang="ts">
export default {
  name: "FleetMembersFilterForm",
};
</script>

<script lang="ts" setup>
import { useListFilterKeys } from "@/shared/components/FilteredList/filterKeys";
import BaseSelect from "@/shared/components/base/Select/index.vue";
import RadioList from "@/shared/components/base/RadioList/index.vue";
import FormCheckbox from "@/shared/components/base/FormCheckbox/index.vue";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import FormDatePicker from "@/shared/components/base/FormDatePicker/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import {
  FleetMemberQuery,
  type FilterOption,
  useFleetRoles,
} from "@/services/fyApi";
import { useI18n } from "@/shared/composables/useI18n";
import { useFilters } from "@/shared/composables/useFilters";
import { useFeatures } from "@/frontend/composables/useFeatures";
import { useFleetAwardOptions } from "@/frontend/composables/useFleetAwardOptions";
import { FeatureFlagName, useFleet } from "@/services/fyApi";
import {
  MEMBERS_VIEW_FILTER_KEYS,
  type MembersView,
} from "@/frontend/composables/useMembersView";

type Props = {
  variant?: MembersView;
};

const props = withDefaults(defineProps<Props>(), {
  variant: "members",
});

const { t } = useI18n();

const { filter, resetFilter, isFilterSelected, filters } =
  useFilters<FleetMemberQuery>({
    updateCallback: setupForm,
  });

// Only the fields this variant asks about, read from the same map the page
// clears the other variant's by, so a field added here cannot be forgotten
// there and go on filtering the list that never shows it.
const variantFilters = () =>
  Object.fromEntries(
    MEMBERS_VIEW_FILTER_KEYS[props.variant].map((key) => [
      key,
      // A multi-select binds to an array; unset, that has to be an empty one.
      key === "stateIn" || key === "withAwards"
        ? filters.value[key] || []
        : filters.value[key],
    ]),
  ) as FleetMemberQuery;

function setupForm() {
  form.value = {
    // A link from before the combined search still carries `usernameCont`; left
    // in the URL it would narrow every search typed into the box.
    searchCont: filters.value.searchCont || filters.value.usernameCont,
    usernameCont: undefined,
    roleIn: filters.value.roleIn || [],
    sorts: filters.value.sorts,
    ...variantFilters(),
  };
}

const form = ref<FleetMemberQuery>({});

setupForm();

/*
 * The view is not a filter, so it is kept out of `filters` -- which means a
 * bare switch between the roster and the invites changes nothing this form
 * watches. Without this the form keeps the fields it was holding for the list
 * it has just left, and writes them back into the URL on the next keystroke.
 */
watch(() => props.variant, setupForm);

watch(
  () => form.value,
  () => {
    filter(form.value);
  },
  { deep: true },
);

const route = useRoute();

const fleetSlug = computed(() => route.params.slug as string);

const { data: fleetRoles } = useFleetRoles(fleetSlug);

const { data: fleet } = useFleet(fleetSlug);

const { isFleetFeatureEnabled } = useFeatures();

const awardsEnabled = computed(() =>
  isFleetFeatureEnabled(fleet.value, FeatureFlagName.FLEET_AWARDS),
);

const { options: awardOptions } = useFleetAwardOptions(
  fleetSlug,
  awardsEnabled,
);

// The fleet's own names, keyed by slug: a renamed role keeps its slug, so a
// saved filter or a shared link still means the same role.
const roleOptions = computed<FilterOption[]>(() =>
  (fleetRoles.value ?? []).map((role) => ({
    label: role.name,
    value: role.slug,
  })),
);

const verifiedOptions = [
  {
    label: t("labels.filters.fleets.members.verifiedYes"),
    value: "true",
  },
  {
    label: t("labels.filters.fleets.members.verifiedNo"),
    value: "false",
  },
];

const stateOptions: FilterOption[] = [
  {
    label: t("labels.fleet.members.invited"),
    value: "invited",
  },
  {
    label: t("labels.fleet.members.requested"),
    value: "requested",
  },
  {
    label: t("labels.fleet.members.declined"),
    value: "declined",
  },
];

useListFilterKeys(() => form.value);
</script>

<template>
  <form @submit.prevent="filter(form)">
    <FormInput
      id="member-search"
      name="member-search"
      v-model="form.searchCont"
      translation-key="filters.fleets.members.search"
      :no-label="true"
      :clearable="true"
    />

    <BaseSelect
      v-model="form.roleIn"
      :options="roleOptions"
      :label="t('labels.filters.fleets.members.role')"
      name="role"
      :multiple="true"
      :no-label="true"
    />

    <template v-if="variant === 'members'">
      <div class="row">
        <div class="col-6">
          <FormDatePicker
            v-model="form.acceptedAtGteq"
            name="accepted-at-gteq"
            translation-key="filters.fleets.members.acceptedAtGt"
            :no-placeholder="true"
          />
        </div>
        <div class="col-6">
          <FormDatePicker
            v-model="form.acceptedAtLteq"
            name="accepted-at-lteq"
            translation-key="filters.fleets.members.acceptedAtLt"
            :no-placeholder="true"
          />
        </div>
      </div>

      <FormDatePicker
        v-model="form.inactiveSince"
        name="inactive-since"
        translation-key="filters.fleets.members.inactiveSince"
        :no-placeholder="true"
      />

      <RadioList
        v-model="form.verifiedEq"
        :label="t('labels.filters.fleets.members.verified')"
        :reset-label="t('labels.all')"
        :options="verifiedOptions"
        name="verifiedEq"
      />

      <BaseSelect
        v-if="awardOptions.length"
        v-model="form.withAwards"
        :options="awardOptions"
        :label="t('fleetAwards.labels.filter')"
        name="with-awards"
        :multiple="true"
        :searchable="true"
        :unsorted="true"
        :no-label="true"
      />

      <FormCheckbox
        v-model="form.withoutRsiHandle"
        name="withoutRsiHandle"
        :label="t('labels.filters.fleets.members.withoutRsiHandle')"
      />
      <FormCheckbox
        v-model="form.withoutDiscord"
        name="withoutDiscord"
        :label="t('labels.filters.fleets.members.withoutDiscord')"
      />
      <FormCheckbox
        v-model="form.withoutSquadron"
        name="withoutSquadron"
        :label="t('labels.filters.fleets.members.withoutSquadron')"
      />
    </template>

    <template v-if="variant === 'invites'">
      <BaseSelect
        v-model="form.stateIn"
        :options="stateOptions"
        :label="t('labels.filters.fleets.members.state')"
        name="state"
        :multiple="true"
        :no-label="true"
      />

      <div class="row">
        <div class="col-6">
          <FormDatePicker
            v-model="form.invitedAtGteq"
            name="invited-at-gteq"
            translation-key="filters.fleets.members.invitedAtGt"
            :no-placeholder="true"
          />
        </div>
        <div class="col-6">
          <FormDatePicker
            v-model="form.invitedAtLteq"
            name="invited-at-lteq"
            translation-key="filters.fleets.members.invitedAtLt"
            :no-placeholder="true"
          />
        </div>
      </div>

      <div class="row">
        <div class="col-6">
          <FormDatePicker
            v-model="form.requestedAtGteq"
            name="requested-at-gteq"
            translation-key="filters.fleets.members.requestedAtGt"
            :no-placeholder="true"
          />
        </div>
        <div class="col-6">
          <FormDatePicker
            v-model="form.requestedAtLteq"
            name="requested-at-lteq"
            translation-key="filters.fleets.members.requestedAtLt"
            :no-placeholder="true"
          />
        </div>
      </div>

      <div class="row">
        <div class="col-6">
          <FormDatePicker
            v-model="form.declinedAtGteq"
            name="declined-at-gteq"
            translation-key="filters.fleets.members.declinedAtGt"
            :no-placeholder="true"
          />
        </div>
        <div class="col-6">
          <FormDatePicker
            v-model="form.declinedAtLteq"
            name="declined-at-lteq"
            translation-key="filters.fleets.members.declinedAtLt"
            :no-placeholder="true"
          />
        </div>
      </div>
    </template>

    <Btn :disabled="!isFilterSelected" :block="true" @click="resetFilter">
      <i class="fa-light fa-times" />
      {{ t("actions.resetFilter") }}
    </Btn>
  </form>
</template>
