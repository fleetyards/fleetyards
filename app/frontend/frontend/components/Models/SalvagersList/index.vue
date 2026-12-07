<script lang="ts">
export default {
  name: "ModelsSalvagersList",
};
</script>

<script lang="ts" setup>
import ModelSection from "@/frontend/components/Models/Section/index.vue";
import AsyncData from "@/shared/components/AsyncData.vue";
import Panel from "@/shared/components/base/Panel/index.vue";
import PanelHeading from "@/shared/components/base/Panel/Heading/index.vue";
import { PanelHeadingShadowEnum } from "@/shared/components/base/Panel/Heading/types";
import { HeadingLevelEnum } from "@/shared/components/base/Heading/types";
import Pill from "@/shared/components/base/Pill/index.vue";
import { PillVariantsEnum } from "@/shared/components/base/Pill/types";
import { useI18n } from "@/shared/composables/useI18n";
import { useMobile } from "@/shared/composables/useMobile";
import { useWebpCheck } from "@/shared/composables/useWebpCheck";
import { useSalvageLabels } from "@/frontend/composables/useSalvageLabels";
import fallbackImageJpg from "@/images/fallback/store_image.jpg";
import fallbackImage from "@/images/fallback/store_image.webp";
import {
  type ModelSalvager,
  SalvageActionEnum,
  useModelSalvagers,
} from "@/services/fyApi";

interface Props {
  modelSlug: string;
}

const props = defineProps<Props>();

const { data, ...asyncStatus } = useModelSalvagers(props.modelSlug);

const { t } = useI18n();

const { actionLabel, actionVariant, passTime, radius } = useSalvageLabels();

const mobile = useMobile();

const { supported: webpSupported } = useWebpCheck();

const order: SalvageActionEnum[] = [
  SalvageActionEnum.DISINTEGRATE,
  SalvageActionEnum.FRACTURE,
];

const salvagers = computed(() =>
  (data.value?.salvagers ?? [])
    .filter((salvager) => order.includes(salvager.action))
    .sort(
      (a, b) =>
        order.indexOf(a.action) - order.indexOf(b.action) ||
        (a.seconds ?? 0) - (b.seconds ?? 0),
    ),
);

const countOf = (action: SalvageActionEnum) =>
  salvagers.value.filter((salvager) => salvager.action === action).length;

const summary = computed(() => {
  const disintegrate = countOf(SalvageActionEnum.DISINTEGRATE);
  const fracture = countOf(SalvageActionEnum.FRACTURE);

  return [
    disintegrate &&
      t("labels.salvageMetrics.salvagedByDisintegrate", {
        count: disintegrate,
      }),
    fracture &&
      t("labels.salvageMetrics.salvagedByFracture", { count: fracture }),
  ]
    .filter(Boolean)
    .join(" ");
});

const isEmpty = computed(
  () =>
    !salvagers.value.length &&
    (asyncStatus.isSuccess.value || asyncStatus.isError.value),
);

const storeImage = (item: ModelSalvager) => {
  if (mobile.value && item.storeImage?.mediumUrl) {
    return item.storeImage.mediumUrl;
  }

  if (item.storeImage?.largeUrl) {
    return item.storeImage.largeUrl;
  }

  return webpSupported.value ? fallbackImage : fallbackImageJpg;
};
</script>

<template>
  <ModelSection
    v-if="!isEmpty"
    anchor="salvaged-by"
    :model-slug="modelSlug"
    :title="t('labels.salvageMetrics.salvagedBy')"
  >
    <AsyncData :async-status="asyncStatus" inline-spinner hide-error>
      <template #resolved>
        <p class="salvagers__summary" data-test="salvagers-summary">
          {{ summary }}
        </p>
        <p class="salvagers__hint">
          {{
            t("labels.salvageMetrics.salvagedByHint", {
              radius: radius(data?.hullRadius),
            })
          }}
        </p>
        <transition-group
          name="fade-list"
          class="salvagers__grid"
          tag="div"
          appear
        >
          <div
            v-for="item in salvagers"
            :key="`salvaged-by-${item.slug}`"
            class="fade-list-item"
            data-test="salvager"
          >
            <router-link
              class="salvagers__link"
              :to="{
                name: 'ship',
                params: { slug: item.slug },
                hash: '#salvage-reach',
              }"
            >
              <Panel :bg-image="storeImage(item)">
                <PanelHeading
                  :shadow="PanelHeadingShadowEnum.TOP"
                  :level="HeadingLevelEnum.H3"
                >
                  {{ item.name }}

                  <template #subtitle>
                    <span class="salvagers__pills">
                      <Pill :variant="actionVariant(item.action)" uppercase>
                        {{ actionLabel(item.action) }}
                      </Pill>
                      <Pill
                        v-if="passTime(item.seconds)"
                        :variant="PillVariantsEnum.NEUTRAL"
                        uppercase
                      >
                        {{ passTime(item.seconds) }}
                      </Pill>
                    </span>
                  </template>
                </PanelHeading>
              </Panel>
            </router-link>
          </div>
        </transition-group>
      </template>
    </AsyncData>
  </ModelSection>
</template>

<style lang="scss" scoped>
.salvagers__summary {
  margin-bottom: 0.25rem;
  font-weight: 600;
}

.salvagers__hint {
  color: color.adjust($text-color, $lightness: -20%);
}

.salvagers__grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(220px, 1fr));
  gap: 1rem;
}

.salvagers__pills {
  display: flex;
  flex-wrap: wrap;
  gap: 0.5rem;
  margin-top: 0.5rem;
}

.salvagers__link {
  --panel-image-height: 160px;

  display: block;
  text-decoration: none;
}
</style>
