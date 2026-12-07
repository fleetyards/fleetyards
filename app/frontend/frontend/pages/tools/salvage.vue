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
import { useModelSalvageTargets, useSalvageShips } from "@/services/fyApi";

const { t } = useI18n();

const route = useRoute();
const router = useRouter();

const { radius, reachSummary, reachLimits } = useSalvageLabels();

const storeImageUrl = useStoreImageUrl();

const { data: salvageShips, ...shipsStatus } = useSalvageShips();

// Furthest reach first, so the picker reads from the ship that takes the
// largest hulls down to the smallest.
const salvagers = computed(() =>
  [...(salvageShips.value?.salvagers ?? [])].sort(
    (a, b) =>
      (b.disintegrationMaxRadius ?? 0) - (a.disintegrationMaxRadius ?? 0) ||
      a.name.localeCompare(b.name),
  ),
);

const current = computed(() => {
  const slug = route.query.salvager;

  return (
    salvagers.value.find((salvager) => salvager.slug === slug) ??
    salvagers.value[0]
  );
});

const select = (slug: string) => {
  router.replace({ query: { ...route.query, salvager: slug } });
};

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
      <div class="salvage-page__picker" role="group">
        <button
          v-for="salvager in salvagers"
          :key="salvager.slug"
          type="button"
          class="salvage-page__pick"
          :aria-pressed="salvager.slug === current?.slug"
          :data-test="`salvage-pick-${salvager.slug}`"
          @click="select(salvager.slug)"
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
        </button>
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
  padding: 0;
  border: 0;
  background: none;
  color: inherit;
  text-align: left;
  cursor: pointer;
}

.salvage-page__limits {
  display: flex;
  flex-wrap: wrap;
  gap: 0.5rem;
  margin-top: 0.5rem;
}
</style>
