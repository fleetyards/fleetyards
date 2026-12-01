<script lang="ts">
export default {
  name: "FleetMemberAwardBadges",
};
</script>

<script lang="ts" setup>
import AwardMark from "@/frontend/components/Fleets/Awards/AwardMark/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import {
  useFleetAwards,
  type FleetAward,
  type FleetMemberAwardRef,
} from "@/services/fyApi";

type Props = {
  fleetSlug: string;
  awards: FleetMemberAwardRef[];
  max?: number;
};

const props = withDefaults(defineProps<Props>(), {
  max: 6,
});

const { t } = useI18n();

// One query for the whole roster: every row asks for the same fleet's awards.
const { data } = useFleetAwards(() => props.fleetSlug);

const byId = computed(
  () => new Map((data.value?.items ?? []).map((award) => [award.id, award])),
);

type Badge = { key: string; award: FleetAward; expired: boolean };

// Ranks first, then qualifications, then commendations; current before lapsed.
const KIND_ORDER = { rank: 0, qualification: 1, commendation: 2 } as const;

const badges = computed<Badge[]>(() =>
  props.awards
    .flatMap((held) => {
      const award = byId.value.get(held.awardId);

      return award ? [{ key: held.id, award, expired: held.expired }] : [];
    })
    .sort(
      (a, b) =>
        Number(a.expired) - Number(b.expired) ||
        KIND_ORDER[a.award.kind] - KIND_ORDER[b.award.kind],
    ),
);

const shown = computed(() => badges.value.slice(0, props.max));

const hidden = computed(() => badges.value.slice(props.max));

const tooltipFor = (badge: Badge) =>
  badge.expired
    ? t("fleetAwards.labels.expiredName", { name: badge.award.name })
    : badge.award.name;
</script>

<template>
  <span v-if="badges.length" class="member-award-badges">
    <AwardMark
      v-for="badge in shown"
      :key="badge.key"
      v-tooltip="tooltipFor(badge)"
      :award="badge.award"
      :muted="badge.expired"
      :data-test="`member-award-${badge.award.id}`"
    />
    <span
      v-if="hidden.length"
      v-tooltip="hidden.map(tooltipFor).join(', ')"
      class="member-award-badges__more"
    >
      +{{ hidden.length }}
    </span>
  </span>
</template>

<style lang="scss" scoped>
.member-award-badges {
  display: inline-flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 6px;
  font-size: 0.9em;
}

.member-award-badges__more {
  font-size: 0.8em;
  color: var(--color-text-dim);
}
</style>
