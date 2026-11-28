<script lang="ts">
export default {
  name: "CrewPositions",
};
</script>

<script lang="ts" setup>
import Loader from "@/shared/components/Loader/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import {
  useModelPositions as useModelPositionsQuery,
  type Model,
} from "@/services/fyApi";
import {
  crewPositionIcon,
  groupCrewPositions,
} from "@/frontend/utils/crewPositions";

type Props = {
  model: Model;
  // Without its own heading, inside a card that has one.
  headless?: boolean;
};

const props = withDefaults(defineProps<Props>(), {
  headless: false,
});

const { t } = useI18n();

const { isLoading, data: positions } = useModelPositionsQuery(
  props.model.slug,
  {
    query: { enabled: !!props.model },
  },
);

const groupedPositions = computed(() => groupCrewPositions(positions.value));
</script>

<template>
  <div
    v-if="positions?.length || isLoading"
    class="crew-positions"
    :class="{ 'crew-positions--loading': isLoading }"
  >
    <h2 v-if="!headless" class="crew-positions__label">
      {{ t("labels.model.crewPositions") }}
    </h2>
    <div v-if="positions?.length" class="crew-positions__list">
      <div
        v-for="group in groupedPositions"
        :key="`${group.position.positionType}-${group.position.name}`"
        class="crew-positions__item"
      >
        <span class="crew-positions__count" v-if="group.count > 1">
          {{ group.count }}x
        </span>
        <i :class="crewPositionIcon(group.position.positionType)" />
        <span class="crew-positions__name">{{ group.position.name }}</span>
        <span
          class="crew-positions__source"
          v-if="group.position.source === 'curated'"
        >
          <i
            class="fa-light fa-pen-to-square"
            v-tooltip="t('labels.model.curatedPosition')"
          />
        </span>
      </div>
    </div>
    <Loader :loading="isLoading" />
  </div>
</template>

<style lang="scss" scoped>
@import "index";
</style>
