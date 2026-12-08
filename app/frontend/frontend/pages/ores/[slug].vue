<script lang="ts">
export default {
  name: "OrePage",
};
</script>

<script lang="ts" setup>
import AsyncData from "@/shared/components/AsyncData.vue";
import BreadCrumbs from "@/shared/components/BreadCrumbs/index.vue";
import Heading from "@/shared/components/base/Heading/index.vue";
import OreDeposits from "@/frontend/components/Ores/Deposits/index.vue";
import { type Crumb } from "@/shared/components/BreadCrumbs/types";
import { useI18n } from "@/shared/composables/useI18n";
import { useMetaInfo } from "@/shared/composables/useMetaInfo";
import { useOreFigures } from "@/frontend/composables/useOreFigures";
import { useOre } from "@/services/fyApi";

const { t } = useI18n();
const { number, percent } = useOreFigures();
const { updateMetaInfo } = useMetaInfo();
const route = useRoute();

const slug = computed(() => route.params.slug as string);

const { data: ore, ...asyncStatus } = useOre(slug);

const crumbs = computed<Crumb[]>(() => [
  { to: { name: "ores" }, label: t("nav.catalogue.ores") },
]);

const properties = computed(() => {
  const value = ore.value;
  if (!value) return [];

  const window =
    value.optimalWindowMidpoint == null
      ? undefined
      : value.optimalWindowRandomness
        ? t("labels.ore.optimalWindowValue", {
            midpoint: percent(value.optimalWindowMidpoint),
            randomness: percent(value.optimalWindowRandomness),
          })
        : percent(value.optimalWindowMidpoint);

  return [
    { key: "resistance", value: percent(value.resistance) },
    { key: "instability", value: number(value.instability) },
    { key: "optimalWindow", value: window },
    {
      key: "optimalWindowThinness",
      value: number(value.optimalWindowThinness),
    },
    { key: "explosionMultiplier", value: number(value.explosionMultiplier) },
    { key: "clusterFactor", value: percent(value.clusterFactor) },
    {
      key: "density",
      value:
        value.density == null
          ? undefined
          : t("labels.ore.densityValue", { value: number(value.density) }),
    },
  ].filter((property): property is { key: string; value: string } =>
    Boolean(property.value),
  );
});

watch(
  () => ore.value,
  (value) => {
    if (!value) return;

    updateMetaInfo({ title: value.name });
  },
  { immediate: true },
);
</script>

<template>
  <AsyncData :async-status="asyncStatus">
    <template #resolved>
      <div v-if="ore" class="mission-page ore-page">
        <BreadCrumbs :crumbs="crumbs" />

        <div class="mission-page__masthead">
          <div class="mission-page__title">
            <Heading hero>{{ ore.name }}</Heading>
          </div>

          <div class="mission-page__badges">
            <span
              v-for="category in ore.categories"
              :key="category"
              class="mission-page__badge"
            >
              <span class="mission-page__badge-value">
                {{ t(`labels.ore.categories.${category}`) }}
              </span>
            </span>

            <span v-if="ore.commodity" class="mission-page__badge">
              <span class="mission-page__badge-label">
                {{ t("labels.ore.commodity") }}
              </span>
              <span class="mission-page__badge-value">
                <router-link
                  :to="{
                    name: 'commodity',
                    params: { slug: ore.commodity.slug },
                  }"
                >
                  {{ ore.commodity.name }}
                </router-link>
              </span>
            </span>
          </div>
        </div>

        <section v-if="properties.length" class="mission-page__panel">
          <h2 class="mission-page__panel-title">
            {{ t("labels.ore.properties") }}
          </h2>

          <dl class="mission-page__axes">
            <div
              v-for="property in properties"
              :key="property.key"
              class="mission-page__axis"
            >
              <dt class="mission-page__axis-label">
                {{ t(`labels.ore.${property.key}`) }}
              </dt>
              <dd class="ore-page__value">{{ property.value }}</dd>
            </div>
          </dl>
        </section>

        <section class="ore-page__section">
          <Heading level="h2">{{ t("labels.ore.deposits") }}</Heading>
          <p class="ore-page__hint">{{ t("labels.ore.depositsHint") }}</p>

          <OreDeposits :deposits="ore.deposits" />
        </section>
      </div>
    </template>
  </AsyncData>
</template>

<style lang="scss" scoped>
@import "@/frontend/pages/missions/index";

.ore-page {
  &__value {
    margin: 0;
    font-size: 0.875rem;
    font-variant-numeric: tabular-nums;
    color: var(--color-text, #c8c8c8);
  }

  &__section {
    display: flex;
    flex-direction: column;
    gap: 12px;
  }

  &__hint {
    margin: 0;
    font-size: 0.8125rem;
    color: var(--color-text-dim, #959595);
  }
}
</style>
