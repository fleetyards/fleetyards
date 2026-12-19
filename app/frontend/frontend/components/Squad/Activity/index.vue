<script lang="ts">
export default {
  name: "SquadActivity",
};
</script>

<script lang="ts" setup>
import { format } from "date-fns";
import MetricsCard from "@/frontend/components/Models/MetricsCard/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import type { SquadEvent } from "@/frontend/composables/useSquadLive";
import { shipLabel } from "@/frontend/components/Squad/format";

type Props = {
  events: SquadEvent[];
};

defineProps<Props>();

const { t } = useI18n();

const text = (event: SquadEvent) =>
  event.kind === "downed" && event.location
    ? t("squad.activity.downedAt", {
        username: event.username,
        location: event.location,
      })
    : t(`squad.activity.${event.kind}`, {
        username: event.username,
        ship: event.ship && shipLabel(event.ship),
      });
</script>

<template>
  <MetricsCard
    :title="t('squad.activity.title')"
    variant="slim"
    data-test="squad-activity"
  >
    <ol v-if="events.length" class="squad-activity">
      <li
        v-for="event in events"
        :key="event.id"
        class="squad-activity__item"
        :data-test="`squad-activity-${event.kind}`"
      >
        <time class="squad-activity__at" :datetime="event.at.toISOString()">
          {{ format(event.at, "HH:mm:ss") }}
        </time>
        <span>{{ text(event) }}</span>
      </li>
    </ol>
    <p v-else class="squad-activity__empty">
      {{ t("squad.activity.empty") }}
    </p>
  </MetricsCard>
</template>

<style lang="scss" scoped>
.squad-activity {
  margin: 0;
  padding: 0;
  font-size: 0.8125rem;
  list-style: none;
}

.squad-activity__item {
  display: flex;
  align-items: flex-start;
  gap: 12px;
  padding: 6px 0;
  border-top: 1px solid rgba($gray-light, 0.16);

  &:first-child {
    border-top: 0;
  }
}

.squad-activity__at {
  flex: none;
  color: var(--color-text-dim, #959595);
  font-variant-numeric: tabular-nums;
}

.squad-activity__empty {
  margin: 0;
  color: var(--color-text-dim, #959595);
  font-size: 0.8125rem;
}
</style>
