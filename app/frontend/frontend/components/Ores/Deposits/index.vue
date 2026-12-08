<script lang="ts">
export default {
  name: "OreDeposits",
};
</script>

<script lang="ts" setup>
import RockSize from "@/frontend/components/Ores/RockSize/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { type OreDeposit } from "@/services/fyApi";

type Props = {
  deposits: OreDeposit[];
};

defineProps<Props>();

const { t, toNumber } = useI18n();

const percent = (value: number) => String(toNumber(value, "percent"));
</script>

<template>
  <ul class="ore-deposits">
    <li
      v-for="(deposit, index) in deposits"
      :key="`${deposit.name}-${deposit.category}-${deposit.setting}-${index}`"
      class="ore-deposits__deposit"
      data-test="ore-deposit"
    >
      <div class="ore-deposits__head">
        <span class="ore-deposits__name">{{ deposit.name }}</span>
        <span class="ore-deposits__kind">
          {{ t(`labels.ore.categories.${deposit.category}`) }}
          <template v-if="deposit.setting">
            · {{ t(`labels.ore.settings.${deposit.setting}`) }}
          </template>
        </span>
        <span class="ore-deposits__share">
          {{
            t("labels.ore.shareRange", {
              min: percent(deposit.minPercentage),
              max: percent(deposit.maxPercentage),
            })
          }}
        </span>
      </div>

      <RockSize
        :scu-min="deposit.scuMin"
        :scu-max="deposit.scuMax"
        :mass-min="deposit.massMin"
        :mass-max="deposit.massMax"
      />

      <ul v-if="deposit.spawns.length" class="ore-deposits__spawns">
        <li v-for="spawn in deposit.spawns" :key="spawn.name">
          <router-link
            v-if="spawn.location"
            :to="{ name: 'location', params: { slug: spawn.location.slug } }"
            class="ore-deposits__spawn ore-deposits__spawn--link"
          >
            {{ spawn.name }}
            <span class="ore-deposits__spawn-share">
              {{ percent(spawn.share * 100) }}
            </span>
          </router-link>
          <span v-else class="ore-deposits__spawn">
            {{ spawn.name }}
            <span class="ore-deposits__spawn-share">
              {{ percent(spawn.share * 100) }}
            </span>
          </span>
        </li>
      </ul>
      <p v-else class="ore-deposits__none">{{ t("labels.ore.noSpawns") }}</p>
    </li>
  </ul>
</template>

<style lang="scss" scoped>
.ore-deposits {
  display: flex;
  flex-direction: column;
  gap: 12px;
  margin: 0;
  padding: 0;
  list-style: none;

  &__deposit {
    display: flex;
    flex-direction: column;
    gap: 8px;
    padding: 12px;
    background-color: var(--color-surface-raised, rgb(33 37 41 / 0.6));
    border: 1px solid var(--color-edge-faint, rgb(122 130 136 / 0.16));
    border-radius: 6px;
  }

  &__head {
    display: flex;
    flex-wrap: wrap;
    align-items: baseline;
    gap: 4px 12px;
  }

  &__name {
    font-weight: 600;
    color: var(--color-text-bright, #fff);
  }

  &__kind {
    font-size: 0.75rem;
    color: var(--color-text-dim, #959595);
  }

  &__share {
    margin-left: auto;
    font-variant-numeric: tabular-nums;
    font-weight: 600;
    color: var(--color-text, #c8c8c8);
  }

  &__spawns {
    display: flex;
    flex-wrap: wrap;
    gap: 6px;
    margin: 0;
    padding: 0;
    list-style: none;
  }

  &__spawn {
    display: inline-flex;
    align-items: baseline;
    gap: 6px;
    padding: 3px 9px;
    font-size: 0.75rem;
    font-weight: 600;
    color: var(--color-text, #c8c8c8);
    background-color: var(--color-control-hover, rgb(52 58 64 / 0.95));
    border: 1px solid var(--color-edge-faint, rgb(122 130 136 / 0.16));
    border-radius: 4px;

    &--link:hover,
    &--link:focus-visible {
      border-color: var(--color-primary, #428bca);
      color: #fff;
    }
  }

  &__spawn-share {
    font-weight: 400;
    font-variant-numeric: tabular-nums;
    color: var(--color-text-dim, #959595);
  }

  &__none {
    margin: 0;
    font-size: 0.75rem;
    color: var(--color-text-dim, #959595);
  }
}
</style>
