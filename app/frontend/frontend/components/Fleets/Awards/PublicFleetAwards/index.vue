<script lang="ts">
export default {
  name: "FleetPublicFleetAwards",
};
</script>

<script lang="ts" setup>
import AwardMark from "@/frontend/components/Fleets/Awards/AwardMark/index.vue";
import Heading from "@/shared/components/base/Heading/index.vue";
import {
  HeadingAlignmentEnum,
  HeadingLevelEnum,
} from "@/shared/components/base/Heading/types";
import { useI18n } from "@/shared/composables/useI18n";
import type { PublicFleetAwardsList } from "@/services/fyApi";

type Props = {
  list: PublicFleetAwardsList;
};

const props = defineProps<Props>();

const { t } = useI18n();

// Each kind, then each rank track in the fleet's order with its steps lowest
// first, the way the fleet arranged them.
const groups = computed(() => {
  const kinds = (["qualification", "commendation"] as const).map((kind) => ({
    key: kind,
    title: t(`fleetAwards.labels.kindsPlural.${kind}`),
    awards: props.list.items.filter(
      (award) => award.kind === kind && !award.trackId,
    ),
  }));

  const tracks = props.list.tracks.map((track) => ({
    key: track.id,
    title: track.name,
    awards: props.list.items.filter((award) => award.trackId === track.id),
  }));

  return [...kinds, ...tracks].filter((group) => group.awards.length);
});
</script>

<template>
  <section v-if="groups.length" class="public-awards">
    <Heading
      :level="HeadingLevelEnum.H2"
      :alignment="HeadingAlignmentEnum.CENTER"
    >
      {{ t("fleetAwards.labels.title") }}
    </Heading>
    <div v-for="group in groups" :key="group.key" class="public-awards__group">
      <h3>{{ group.title }}</h3>
      <ul>
        <li
          v-for="award in group.awards"
          :key="award.id"
          v-tooltip="award.description || undefined"
        >
          <AwardMark class="public-awards__mark" :award="award" />
          <span class="public-awards__name">{{ award.name }}</span>
          <span class="public-awards__count">
            {{ t("fleetAwards.labels.holders", { count: award.holderCount }) }}
          </span>
        </li>
      </ul>
    </div>
  </section>
</template>

<style lang="scss" scoped>
.public-awards {
  margin-top: 24px;
}

.public-awards__group {
  h3 {
    margin: 16px 0 8px;
    font-size: 1em;
    color: var(--color-text-dim);
  }

  ul {
    display: flex;
    flex-wrap: wrap;
    gap: 8px;
    margin: 0;
    padding: 0;
    list-style: none;
  }

  li {
    display: inline-flex;
    align-items: center;
    gap: 8px;
    padding: 6px 10px;
    border: 1px solid var(--color-edge-soft);
    border-radius: 8px;
  }
}

.public-awards__mark {
  font-size: 1.2em;
  color: var(--color-primary);
}

.public-awards__count {
  font-size: 0.85em;
  font-variant-numeric: tabular-nums;
  color: var(--color-text-dim);
}
</style>
