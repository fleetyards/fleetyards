<script lang="ts">
export default {
  name: "FleetMemberAwardBadges",
};
</script>

<script lang="ts" setup>
import AwardMark from "@/frontend/components/Fleets/Awards/AwardMark/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { escapeHtml } from "@/shared/utils/Markdown";
import {
  useFleetAwards,
  useFleetAwardTracks,
  type FleetAward,
  type FleetMemberAwardRef,
} from "@/services/fyApi";

type Props = {
  fleetSlug: string;
  awards: FleetMemberAwardRef[];
  max?: number;
};

const props = withDefaults(defineProps<Props>(), {
  max: 4,
});

const { t, l } = useI18n();

// One query each for the whole roster: every row asks for the same fleet.
const { data } = useFleetAwards(() => props.fleetSlug);

const { data: tracksData } = useFleetAwardTracks(() => props.fleetSlug);

const byId = computed(
  () => new Map((data.value?.items ?? []).map((award) => [award.id, award])),
);

const trackNames = computed(
  () =>
    new Map(
      (tracksData.value?.items ?? []).map((track) => [track.id, track.name]),
    ),
);

type Badge = {
  key: string;
  award: FleetAward;
  expired: boolean;
  expiresAt?: string | null;
};

// Ranks first, then qualifications, then commendations; current before lapsed.
const KIND_ORDER = { rank: 0, qualification: 1, commendation: 2 } as const;

const badges = computed<Badge[]>(() =>
  props.awards
    .flatMap((held) => {
      const award = byId.value.get(held.awardId);

      return award
        ? [
            {
              key: held.id,
              award,
              expired: held.expired,
              expiresAt: held.expiresAt,
            },
          ]
        : [];
    })
    .sort(
      (a, b) =>
        Number(a.expired) - Number(b.expired) ||
        KIND_ORDER[a.award.kind] - KIND_ORDER[b.award.kind],
    ),
);

const shown = computed(() => badges.value.slice(0, props.max));

const hiddenCount = computed(() => badges.value.length - shown.value.length);

const detailsFor = (badge: Badge) => {
  const kind = badge.award.trackId
    ? (trackNames.value.get(badge.award.trackId) ??
      t("fleetAwards.labels.kinds.rank"))
    : t(`fleetAwards.labels.kinds.${badge.award.kind}`);

  if (!badge.expiresAt) return [kind];

  const date = l(badge.expiresAt, "datetime.formats.date");

  return [
    kind,
    badge.expired
      ? t("fleetAwards.labels.expiredOn", { date })
      : t("fleetAwards.labels.expiresOn", { date }),
  ];
};

const summary = computed(() =>
  badges.value
    .map((badge) => [badge.award.name, ...detailsFor(badge)].join(" · "))
    .join(", "),
);

// One row per award that never wraps, so a long one cannot read as two.
// Names are typed by the fleet, so everything is escaped before it is marked up.
const tooltip = computed(() =>
  badges.value
    .map(
      (badge) =>
        `<div style="white-space:nowrap"><strong>${escapeHtml(badge.award.name)}</strong>` +
        `<span style="opacity:.7"> · ${escapeHtml(detailsFor(badge).join(" · "))}</span></div>`,
    )
    .join(""),
);
</script>

<template>
  <span
    v-if="badges.length"
    v-tooltip="{ content: tooltip, html: true }"
    class="member-award-badges"
    tabindex="0"
    :aria-label="summary"
    data-test="member-award-badges"
  >
    <span
      v-for="badge in shown"
      :key="badge.key"
      class="member-award-badges__chip"
      :data-test="`member-award-${badge.award.id}`"
    >
      <AwardMark
        class="member-award-badges__mark"
        :award="badge.award"
        :muted="badge.expired"
      />
    </span>
    <span
      v-if="hiddenCount"
      class="member-award-badges__chip member-award-badges__more"
    >
      +{{ hiddenCount }}
    </span>
  </span>
</template>

<style lang="scss" scoped>
.member-award-badges {
  display: inline-flex;
  align-items: center;
  font-size: 0.8em;
  border-radius: 999px;
  cursor: default;

  &:focus-visible {
    outline: 2px solid var(--color-primary);
    outline-offset: 2px;
  }
}

.member-award-badges__chip {
  display: inline-grid;
  place-items: center;
  width: 1.75em;
  height: 1.75em;
  background: var(--color-gray-darker, #272b30);
  border: 1px solid var(--color-edge-soft);
  border-radius: 50%;
  overflow: hidden;

  & + & {
    margin-left: -0.45em;
  }
}

.member-award-badges__mark {
  font-size: 0.8em;
}

.member-award-badges__more {
  font-size: 0.85em;
  width: auto;
  min-width: 2.2em;
  padding: 0 0.4em;
  border-radius: 999px;
  color: var(--color-text-dim);
}
</style>
