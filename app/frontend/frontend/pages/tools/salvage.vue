<script lang="ts">
export default {
  name: "ToolsSalvagePage",
};
</script>

<script lang="ts" setup>
import Heading from "@/shared/components/base/Heading/index.vue";
import {
  HeadingLevelEnum,
  HeadingSizeEnum,
} from "@/shared/components/base/Heading/types";
import AsyncData from "@/shared/components/AsyncData.vue";
import Panel from "@/shared/components/base/Panel/index.vue";
import PanelHeading from "@/shared/components/base/Panel/Heading/index.vue";
import { PanelHeadingShadowEnum } from "@/shared/components/base/Panel/Heading/types";
import { PanelTonesEnum } from "@/shared/components/base/Panel/types";
import Pill from "@/shared/components/base/Pill/index.vue";
import { PillVariantsEnum } from "@/shared/components/base/Pill/types";
import SalvageMaterials from "@/frontend/components/Salvage/Materials/index.vue";
import SalvageTargetsTable from "@/frontend/components/Salvage/TargetsTable/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { useSalvageLabels } from "@/frontend/composables/useSalvageLabels";
import { useStoreImageUrl } from "@/frontend/composables/useStoreImageUrl";
import {
  type ModelSalvageShip,
  useModelSalvageTargets,
  useSalvageShips,
} from "@/services/fyApi";

const { t } = useI18n();

const route = useRoute();

const { radius, reachSummary, reachLimits } = useSalvageLabels();

const storeImageUrl = useStoreImageUrl();

const { data: salvageShips, ...shipsStatus } = useSalvageShips();

const reachOf = (salvager: ModelSalvageShip) =>
  Math.max(
    salvager.disintegrationMaxRadius ?? 0,
    salvager.fractureMaxRadius ?? 0,
  );

// Furthest reach first, so the picker reads from the ship that takes the
// largest hulls down to the smallest.
const salvagers = computed(() =>
  [...(salvageShips.value?.salvagers ?? [])].sort(
    (a, b) => reachOf(b) - reachOf(a) || a.name.localeCompare(b.name),
  ),
);

const requestedSlug = computed(() => {
  const value = route.query.salvager;

  return typeof value === "string" && value ? value : undefined;
});

// A link naming a ship we do not list gets no stand-in: showing another
// salvager's hulls under its slug would read as that ship's.
const current = computed(() =>
  requestedSlug.value
    ? salvagers.value.find((salvager) => salvager.slug === requestedSlug.value)
    : salvagers.value[0],
);

const pickLink = (slug: string) => ({
  query: { ...route.query, salvager: slug },
});

const currentSlug = computed(() => current.value?.slug ?? "");

const { data: reach, ...reachStatus } = useModelSalvageTargets(currentSlug, {
  query: { enabled: computed(() => !!currentSlug.value) },
});

const targets = computed(() => reach.value?.targets ?? []);
</script>

<template>
  <Heading hero>{{ t(`headlines.${route.meta.title}`) }}</Heading>

  <p class="salvage-page__intro">
    {{ t("labels.salvageMetrics.overviewIntro") }}
  </p>

  <AsyncData :async-status="shipsStatus">
    <template #resolved>
      <p v-if="!salvagers.length" class="salvage-page__hint">
        {{ t("labels.salvageMetrics.noSalvagers") }}
      </p>
      <p
        v-else-if="!current"
        class="salvage-page__hint"
        data-test="salvage-page-unknown"
      >
        {{ t("labels.salvageMetrics.unknownSalvager") }}
      </p>
      <div class="salvage-page__picker">
        <router-link
          v-for="salvager in salvagers"
          :key="salvager.slug"
          :to="pickLink(salvager.slug)"
          replace
          class="salvage-page__pick"
          :aria-current="salvager.slug === current?.slug ? 'true' : undefined"
          :data-test="`salvage-pick-${salvager.slug}`"
        >
          <Panel
            :bg-image="storeImageUrl(salvager.storeImage)"
            :tone="
              salvager.slug === current?.slug
                ? PanelTonesEnum.HIGHLIGHT
                : PanelTonesEnum.NEUTRAL
            "
          >
            <PanelHeading
              :shadow="PanelHeadingShadowEnum.TOP"
              :level="HeadingLevelEnum.H3"
            >
              {{ salvager.name }}
              <template #subtitle>
                <span class="salvage-page__limits">
                  <Pill
                    v-if="salvager.disintegrationMaxRadius"
                    :variant="PillVariantsEnum.SUCCESS"
                  >
                    {{
                      t("labels.salvageMetrics.disintegrationLimit", {
                        radius: radius(salvager.disintegrationMaxRadius),
                      })
                    }}
                  </Pill>
                  <Pill
                    v-if="salvager.fractureMaxRadius"
                    :variant="PillVariantsEnum.WARNING"
                  >
                    {{
                      t("labels.salvageMetrics.fractureLimit", {
                        radius: radius(salvager.fractureMaxRadius),
                      })
                    }}
                  </Pill>
                </span>
              </template>
            </PanelHeading>
          </Panel>
        </router-link>
      </div>

      <template v-if="current">
        <Heading :level="HeadingLevelEnum.H2" :size="HeadingSizeEnum.XXL">
          {{ current.name }}
        </Heading>
        <p class="salvage-page__summary" data-test="salvage-page-summary">
          <template v-if="targets.length">
            {{ reachSummary(targets) }}
          </template>
          {{
            reachLimits(
              current.disintegrationMaxRadius,
              current.fractureMaxRadius,
            )
          }}
        </p>
        <p class="salvage-page__hint">
          {{ t("labels.salvageMetrics.overviewHint") }}
        </p>

        <template v-if="current.materials.length">
          <Heading :level="HeadingLevelEnum.H3" :size="HeadingSizeEnum.LG">
            {{ t("labels.salvageMetrics.materialsTitle") }}
          </Heading>
          <p class="salvage-page__hint">
            {{ t("labels.salvageMetrics.materialsHint") }}
          </p>
          <SalvageMaterials :materials="current.materials" />
        </template>

        <Heading :level="HeadingLevelEnum.H3" :size="HeadingSizeEnum.LG">
          {{ t("labels.salvageMetrics.hullsTitle") }}
        </Heading>
        <AsyncData :async-status="reachStatus" inline-spinner>
          <template #resolved>
            <SalvageTargetsTable :targets="targets" />
          </template>
        </AsyncData>
      </template>
    </template>
  </AsyncData>
</template>

<style lang="scss" scoped>
.salvage-page__intro,
.salvage-page__hint {
  color: color.adjust($text-color, $lightness: -20%);
}

.salvage-page__picker {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(220px, 1fr));
  gap: 1rem;
  margin-bottom: 1.5rem;
}

.salvage-page__pick {
  --panel-image-height: 140px;

  display: block;
  color: inherit;
  text-decoration: none;
}

.salvage-page__limits {
  display: flex;
  flex-wrap: wrap;
  gap: 0.5rem;
  margin-top: 0.5rem;
}
</style>
