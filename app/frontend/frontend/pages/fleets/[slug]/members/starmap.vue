<script lang="ts">
export default {
  name: "FleetMembersStarmapPage",
};
</script>

<script lang="ts" setup>
import { useI18n } from "@/shared/composables/useI18n";
import BreadCrumbs from "@/shared/components/BreadCrumbs/index.vue";
import { type Crumb } from "@/shared/components/BreadCrumbs/types";
import Heading from "@/shared/components/base/Heading/index.vue";
import Loader from "@/shared/components/Loader/index.vue";
import MembersStarMap from "@/frontend/components/Fleets/MembersStarMap/index.vue";
import Starmap from "@/frontend/components/Starmap/index.vue";
import { useFeatures } from "@/frontend/composables/useFeatures";
import {
  FeatureFlagName,
  useFleetMembers as useFleetMembersQuery,
  type Fleet,
  type FleetMember,
  type FleetMembersParams,
  type FleetMemberQuery,
} from "@/services/fyApi";

type Props = {
  fleet: Fleet;
  membership: FleetMember;
};

const props = defineProps<Props>();

const { t } = useI18n();

const { isFleetFeatureEnabled } = useFeatures();

// The game's systems in 3D while the starmap is in beta; the drawn galaxy for
// everyone else.
const newStarmap = computed(() =>
  isFleetFeatureEnabled(props.fleet, FeatureFlagName.STARMAP),
);

const membersQueryParams = computed<FleetMembersParams>(() => ({
  perPage: "all",
  q: {
    stateIn: ["accepted"],
  } as FleetMemberQuery,
}));

const { data: members, ...asyncStatus } = useFleetMembersQuery(
  props.fleet.slug,
  membersQueryParams,
);

const memberItems = computed(() => members.value?.items || []);

const membersWithSystem = computed(() =>
  memberItems.value.filter((member) =>
    newStarmap.value
      ? member.currentLocation != null
      : member.currentSystemCode != null,
  ),
);

const crumbs = computed<Crumb[]>(() => [
  {
    to: {
      name: "fleet",
      params: {
        slug: props.fleet.slug,
      },
    },
    label: props.fleet.name,
  },
  {
    to: {
      name: "fleet-members-index",
      params: {
        slug: props.fleet.slug,
      },
    },
    label: t("nav.fleets.members.index"),
  },
]);
</script>

<template>
  <BreadCrumbs :crumbs="crumbs" />
  <Heading>
    {{ t("headlines.fleets.members.starmap") }}
    <small v-if="membersWithSystem.length" class="text-muted">
      {{ membersWithSystem.length }} / {{ memberItems.length }}
    </small>
  </Heading>

  <Loader :loading="asyncStatus.isLoading.value" />

  <div v-if="newStarmap" class="fleet-members-starmap">
    <Starmap :fleet-slug="fleet.slug" />
  </div>
  <MembersStarMap
    v-else-if="!asyncStatus.isLoading.value"
    :members="memberItems"
  />
</template>

<style lang="scss" scoped>
// The starmap fills what it is given; outside its own fullscreen page it is
// given a screen's worth under the heading.
.fleet-members-starmap {
  display: flex;
  height: calc(100vh - 220px);
  min-height: 480px;
}
</style>
