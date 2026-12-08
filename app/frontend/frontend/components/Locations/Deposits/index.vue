<script lang="ts">
export default {
  name: "LocationDeposits",
};
</script>

<script lang="ts" setup>
import RockSize from "@/frontend/components/Ores/RockSize/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { type LocationDeposit, MiningCategoryEnum } from "@/services/fyApi";

type Props = {
  deposits: LocationDeposit[];
};

const props = defineProps<Props>();

const { t, toNumber } = useI18n();

const percent = (value: number) => String(toNumber(value, "percent"));

const groups = computed(() =>
  Object.values(MiningCategoryEnum)
    .map((category) => ({
      category,
      deposits: props.deposits.filter(
        (deposit) => deposit.category === category,
      ),
    }))
    .filter((group) => group.deposits.length),
);
</script>

<template>
  <section class="location-deposits">
    <div
      v-for="group in groups"
      :key="group.category"
      class="location-deposits__group"
      :data-test="`location-deposits-${group.category}`"
    >
      <span class="location-deposits__kind">
        {{ t(`labels.ore.categories.${group.category}`) }}
      </span>

      <ul class="location-deposits__rocks">
        <li
          v-for="(deposit, index) in group.deposits"
          :key="`${deposit.name}-${deposit.setting}-${index}`"
          class="location-deposits__rock"
        >
          <span class="location-deposits__rock-name">
            {{ deposit.name }}
            <span v-if="deposit.setting" class="location-deposits__setting">
              {{ t(`labels.ore.settings.${deposit.setting}`) }}
            </span>
          </span>
          <span class="location-deposits__share">
            {{ percent(deposit.share * 100) }}
          </span>

          <RockSize
            class="location-deposits__size"
            :scu-min="deposit.scuMin"
            :scu-max="deposit.scuMax"
            :mass-min="deposit.massMin"
            :mass-max="deposit.massMax"
          />

          <span class="location-deposits__ores">
            <router-link
              v-for="ore in deposit.ores"
              :key="ore.slug"
              :to="{ name: 'ore', params: { slug: ore.slug } }"
              class="location-deposits__ore"
            >
              {{ ore.name }}
              <span class="location-deposits__ore-share">
                {{
                  t("labels.ore.shareRange", {
                    min: percent(ore.minPercentage),
                    max: percent(ore.maxPercentage),
                  })
                }}
              </span>
            </router-link>
          </span>
        </li>
      </ul>
    </div>
  </section>
</template>

<style lang="scss" scoped>
// Inside a metrics card, which draws the frame and the title.
.location-deposits {
  display: flex;
  flex-direction: column;
  gap: 12px;

  &__group {
    display: flex;
    flex-direction: column;
    gap: 6px;
  }

  &__kind {
    margin: 0;
    font-family: "Orbitron", tahoma, sans-serif;
    font-size: 0.6875rem;
    font-weight: 500;
    letter-spacing: 0.12em;
    text-transform: uppercase;
    color: var(--color-muted, #7a8288);
  }

  &__rocks {
    display: flex;
    flex-direction: column;
    gap: 8px;
    margin: 0;
    padding: 0;
    list-style: none;
  }

  &__rock {
    display: grid;
    grid-template-columns: 1fr auto;
    gap: 4px 8px;
  }

  &__rock-name {
    font-size: 0.8125rem;
    font-weight: 600;
    color: var(--color-text, #c8c8c8);
  }

  &__setting {
    margin-left: 4px;
    font-weight: 400;
    color: var(--color-text-dim, #959595);
  }

  &__share {
    font-size: 0.8125rem;
    font-variant-numeric: tabular-nums;
    color: var(--color-text-dim, #959595);
  }

  &__size {
    grid-column: 1 / -1;
  }

  &__ores {
    display: flex;
    flex-wrap: wrap;
    grid-column: 1 / -1;
    gap: 6px;
  }

  &__ore {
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

    &:hover,
    &:focus-visible {
      border-color: var(--color-primary, #428bca);
      color: #fff;
    }
  }

  &__ore-share {
    font-weight: 400;
    font-variant-numeric: tabular-nums;
    color: var(--color-text-dim, #959595);
  }
}
</style>
