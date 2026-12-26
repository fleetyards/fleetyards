<script lang="ts">
export default {
  name: "MissionRewards",
};
</script>

<script lang="ts" setup>
import MissionItemName from "@/frontend/components/Missions/ItemName/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import {
  type GameMissionReward,
  GameMissionRewardKindEnum,
} from "@/services/fyApi";

type Props = {
  rewards?: GameMissionReward[];
};

const props = defineProps<Props>();

const { t, toNumber } = useI18n();

// Grouped by kind, in the order the enum declares them, so a mission that pays
// standing with three orgs reads as one block rather than three scattered
// lines. Within a kind the export's own order is kept: a contract declares one
// result per outcome, and that order is the game's.
const groups = computed(() =>
  Object.values(GameMissionRewardKindEnum)
    .map((kind) => ({
      kind,
      rewards: (props.rewards || []).filter((reward) => reward.kind === kind),
    }))
    .filter((group) => group.rewards.length),
);

// A standing loss is stated the same way a gain is -- 16 of the 58 amounts the
// export declares are negative -- so the sign carries the meaning and is never
// dropped. `toNumber` reads zero as not available, and six awards really are
// worth nothing.
const reputationAmount = (reward: GameMissionReward) =>
  reward.amount
    ? `${reward.amount > 0 ? "+" : ""}${toNumber(reward.amount)}`
    : "0";

// `toNumber` with the currency spelled out rather than `toUEC`: seven of the
// eight stated payouts are in aUEC and the eighth is in mercenary scrip, and
// `toUEC` hardcodes the unit and returns markup that would need `v-html`.
const currencyAmount = (reward: GameMissionReward) => {
  const amount = toNumber(reward.amount ?? 0);

  if (!reward.max) return `${amount} ${reward.currency}`;

  return `${amount} – ${toNumber(reward.max)} ${reward.currency}`;
};
</script>

<template>
  <div v-if="groups.length" class="mission-rewards">
    <div
      v-for="group in groups"
      :key="group.kind"
      class="mission-rewards__group"
    >
      <span class="mission-rewards__label">
        {{ t(`labels.gameMission.rewardKinds.${group.kind}`) }}
      </span>

      <ul class="mission-rewards__list">
        <li
          v-for="(reward, index) in group.rewards"
          :key="index"
          class="mission-rewards__item"
        >
          <template v-if="reward.kind === 'reputation'">
            <span class="mission-rewards__value">{{
              reputationAmount(reward)
            }}</span>
            <span v-if="reward.ladderName" class="mission-rewards__note">{{
              reward.ladderName
            }}</span>
            <span v-if="reward.orgName" class="mission-rewards__note">
              <router-link
                v-if="reward.orgSlug"
                :to="{ name: 'faction', params: { slug: reward.orgSlug } }"
              >
                {{ reward.orgName }}
              </router-link>
              <template v-else>{{ reward.orgName }}</template>
            </span>
            <span
              v-if="reward.outcome"
              class="mission-rewards__note"
              data-test="reward-outcome"
              >{{
                t(`labels.gameMission.rewardOutcomes.${reward.outcome}`)
              }}</span
            >
          </template>

          <!-- 2352 of the 2360 contracts that pay leave the figure to the
               game, so this says which of the two a reader is looking at
               rather than showing a blank where a number should be. -->
          <template v-else-if="reward.kind === 'currency'">
            <span v-if="reward.calculated" class="mission-rewards__note">{{
              t("labels.gameMission.calculatedInGame")
            }}</span>
            <span v-else class="mission-rewards__value">{{
              currencyAmount(reward)
            }}</span>
          </template>

          <!-- The name the parser resolved out of the export's entity tree.
               An award without one shows its ref, because an award with
               neither would be a blank line. The weight says it is one of
               several sets. -->
          <template v-else-if="reward.kind === 'item'">
            <span class="mission-rewards__value">
              {{ reward.amount ?? 1 }}&times;
              <router-link
                v-if="reward.systemLoadout"
                :to="{
                  name: 'ship',
                  params: { slug: reward.systemLoadout.modelSlug },
                  query: { loadout: reward.systemLoadout.id },
                }"
                data-test="reward-loadout"
                >{{
                  reward.entityName ||
                  `${reward.systemLoadout.modelName} ${reward.systemLoadout.name}`
                }}</router-link
              >
              <MissionItemName
                v-else
                :name="reward.entityName"
                :catalogue-item="reward.catalogueItem"
              />
            </span>
            <span
              v-if="
                !reward.entityName &&
                !reward.catalogueItem &&
                !reward.systemLoadout
              "
              class="mission-rewards__note mission-rewards__note--ref"
              >{{ reward.entityClass }}</span
            >
            <span v-if="reward.weight" class="mission-rewards__note">{{
              t("labels.gameMission.oneOfASet")
            }}</span>
          </template>

          <template v-else>
            <span class="mission-rewards__value">{{ reward.badge }}</span>
          </template>
        </li>
      </ul>
    </div>
  </div>
</template>

<style lang="scss" scoped>
@import "index";
</style>
