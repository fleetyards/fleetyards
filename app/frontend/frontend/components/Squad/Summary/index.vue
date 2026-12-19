<script lang="ts">
export default {
  name: "SquadSummary",
};
</script>

<script lang="ts" setup>
import MetricsCard from "@/frontend/components/Models/MetricsCard/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import type { SquadMemberLive } from "@/frontend/composables/useSquadLive";
import {
  healthOf,
  memberState,
  needsHelp,
  shipLabel,
} from "@/frontend/components/Squad/format";

type Props = {
  members: SquadMemberLive[];
  now: number;
};

const props = defineProps<Props>();

const { t } = useI18n();

const states = computed(() =>
  props.members.map((member) => ({
    member,
    state: memberState(member, props.now),
  })),
);

const sending = computed(() =>
  states.value.filter(({ state }) => state !== "noSignal"),
);

const downed = computed(
  () => states.value.filter(({ state }) => state === "downed").length,
);

const dead = computed(
  () => states.value.filter(({ state }) => state === "dead").length,
);

const helpCount = computed(
  () => states.value.filter(({ state }) => needsHelp(state)).length,
);

const lowest = computed(() =>
  sending.value
    .map(({ member }) => ({ member, health: healthOf(member.status) }))
    .filter(
      (entry): entry is { member: SquadMemberLive; health: number } =>
        entry.health !== undefined,
    )
    .sort((a, b) => a.health - b.health)
    .at(0),
);

const ships = computed(() =>
  sending.value
    .map(({ member }) => member.status?.ship?.className)
    .filter((className): className is string => !!className)
    .map(shipLabel),
);
</script>

<template>
  <MetricsCard
    :title="t('squad.summary.title')"
    variant="slim"
    data-test="squad-summary"
  >
    <div class="metrics-card__hero">
      <div class="metrics-card__tile metrics-card__tile--primary">
        <div class="metrics-card__tile__label">
          {{ t("squad.summary.needHelp") }}
        </div>
        <div class="metrics-card__tile__value" data-test="squad-need-help">
          {{ helpCount }}
        </div>
        <div class="metrics-card__tile__sub">
          {{
            helpCount
              ? t("squad.summary.needHelpSub", { downed, dead })
              : t("squad.summary.allUp")
          }}
        </div>
      </div>
      <div class="metrics-card__tile">
        <div class="metrics-card__tile__label">
          {{ t("squad.summary.lowestHealth") }}
        </div>
        <div class="metrics-card__tile__value">
          {{ lowest?.health ?? "–" }}
        </div>
        <div class="metrics-card__tile__sub">
          {{ lowest?.member.user.username }}
        </div>
      </div>
      <div class="metrics-card__tile">
        <div class="metrics-card__tile__label">
          {{ t("squad.summary.inShips") }}
        </div>
        <div class="metrics-card__tile__value">{{ ships.length }}</div>
        <div class="metrics-card__tile__sub">{{ ships.join(", ") }}</div>
      </div>
      <div class="metrics-card__tile">
        <div class="metrics-card__tile__label">
          {{ t("squad.summary.sharing") }}
        </div>
        <div class="metrics-card__tile__value" data-test="squad-sharing">
          {{ sending.length }}
          <span class="metrics-card__tile__unit">
            {{ t("squad.summary.of", { count: members.length }) }}
          </span>
        </div>
        <div class="metrics-card__tile__sub">
          {{
            t("squad.summary.withoutSignal", {
              count: members.length - sending.length,
            })
          }}
        </div>
      </div>
    </div>
  </MetricsCard>
</template>

<style lang="scss" scoped>
@import "@/shared/components/metricsCard";
</style>
