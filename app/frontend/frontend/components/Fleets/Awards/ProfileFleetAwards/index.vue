<script lang="ts">
export default {
  name: "FleetProfileFleetAwards",
};
</script>

<script lang="ts" setup>
import AwardMark from "@/frontend/components/Fleets/Awards/AwardMark/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import type { UserFleetAwards } from "@/services/fyApi";

type Props = {
  entries: UserFleetAwards[];
};

defineProps<Props>();

const { t, l } = useI18n();
</script>

<template>
  <section
    v-if="entries.length"
    class="profile-fleet-awards"
    data-test="profile-fleet-awards"
  >
    <div
      v-for="entry in entries"
      :key="entry.fleet.slug"
      class="profile-fleet-awards__fleet"
    >
      <router-link
        :to="{ name: 'fleet', params: { slug: entry.fleet.slug } }"
        class="profile-fleet-awards__name"
      >
        <img
          v-if="entry.fleet.logo?.smallUrl"
          :src="entry.fleet.logo.smallUrl"
          alt=""
        />
        {{ entry.fleet.name }}
      </router-link>
      <span class="profile-fleet-awards__marks">
        <AwardMark
          v-for="held in entry.awards"
          :key="held.award.id"
          v-tooltip="
            t('fleetAwards.labels.heldSince', {
              name: held.award.name,
              date: l(held.awardedAt, 'datetime.formats.short'),
            })
          "
          :award="held.award"
        />
      </span>
    </div>
  </section>
</template>

<style lang="scss" scoped>
.profile-fleet-awards {
  display: flex;
  flex-wrap: wrap;
  justify-content: center;
  gap: 8px 24px;
  margin: 12px 0;
}

.profile-fleet-awards__fleet {
  display: inline-flex;
  align-items: center;
  gap: 10px;
}

.profile-fleet-awards__name {
  display: inline-flex;
  align-items: center;
  gap: 6px;

  img {
    width: 20px;
    height: 20px;
    object-fit: contain;
  }
}

.profile-fleet-awards__marks {
  display: inline-flex;
  flex-wrap: wrap;
  gap: 6px;
  font-size: 1.1em;
}
</style>
