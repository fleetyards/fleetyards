<script lang="ts">
export default {
  name: "SalvageSummary",
};
</script>

<script lang="ts" setup>
import Panel from "@/shared/components/base/Panel/index.vue";
import PanelHeading from "@/shared/components/base/Panel/Heading/index.vue";
import PanelBody from "@/shared/components/base/Panel/Body/index.vue";
import { HeadingLevelEnum } from "@/shared/components/base/Heading/types";
import Btn from "@/shared/components/base/Btn/index.vue";
import { BtnSizesEnum } from "@/shared/components/base/Btn/types";
import SalvageMaterials from "@/frontend/components/Salvage/Materials/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { useSalvageLabels } from "@/frontend/composables/useSalvageLabels";
import {
  type ModelSalvageShip,
  type ModelSalvageTarget,
  SalvageActionEnum,
} from "@/services/fyApi";

interface Props {
  salvager: ModelSalvageShip;
  targets: ModelSalvageTarget[];
}

const props = defineProps<Props>();

const { t } = useI18n();

const { passTime, radius } = useSalvageLabels();

const countOf = (action: SalvageActionEnum) =>
  props.targets.filter((target) => target.action === action).length;

const disintegration = computed(() => props.salvager.disintegrationMaxRadius);
const fracture = computed(() => props.salvager.fractureMaxRadius);
const reach = computed(() =>
  Math.max(disintegration.value ?? 0, fracture.value ?? 0),
);

// A fracture field no larger than the disintegration field never gets a hull
// first, so its tile says why it reads zero rather than leaving the reader to
// work it out from two radii.
const fractureSub = computed(() =>
  fracture.value &&
  disintegration.value &&
  fracture.value <= disintegration.value
    ? t("labels.salvageMetrics.tileFractureInside", {
        radius: radius(fracture.value),
      })
    : t("labels.salvageMetrics.tileUpTo", { radius: radius(fracture.value) }),
);

const passRange = computed(() => {
  const seconds = props.targets
    .map((target) => target.seconds)
    .filter((value): value is number => value !== null && value !== undefined);
  if (!seconds.length) return undefined;

  const shortest = passTime(Math.min(...seconds));
  const longest = passTime(Math.max(...seconds));

  return shortest === longest ? shortest : `${shortest} – ${longest}`;
});

const tiles = computed(() =>
  [
    disintegration.value && {
      key: "disintegrate",
      label: t("labels.salvageMetrics.actions.disintegrate"),
      count: countOf(SalvageActionEnum.DISINTEGRATE),
      sub: t("labels.salvageMetrics.tileUpTo", {
        radius: radius(disintegration.value),
      }),
    },
    fracture.value && {
      key: "fracture",
      label: t("labels.salvageMetrics.actions.fracture"),
      count: countOf(SalvageActionEnum.FRACTURE),
      sub: fractureSub.value,
    },
    {
      key: "out-of-reach",
      label: t("labels.salvageMetrics.actions.outOfReach"),
      count: countOf(SalvageActionEnum.OUT_OF_REACH),
      sub: t("labels.salvageMetrics.tileLargerThan", {
        radius: radius(reach.value),
      }),
    },
  ].filter((tile) => !!tile),
);
</script>

<template>
  <Panel class="salvage-summary" data-test="salvage-summary">
    <PanelHeading :level="HeadingLevelEnum.H2">
      {{ salvager.name }}
      <template #actions>
        <Btn
          :to="{ name: 'ship', params: { slug: salvager.slug } }"
          :size="BtnSizesEnum.SM"
          data-test="salvage-summary-ship"
        >
          {{ t("labels.salvageMetrics.shipPage") }}
        </Btn>
      </template>
    </PanelHeading>
    <PanelBody>
      <div class="metrics-card__hero">
        <div
          v-for="tile in tiles"
          :key="tile.key"
          class="metrics-card__tile"
          :data-test="`salvage-tile-${tile.key}`"
        >
          <div class="metrics-card__tile__label">{{ tile.label }}</div>
          <div class="metrics-card__tile__value">
            {{ tile.count }}
            <span class="metrics-card__tile__unit">
              {{ t("labels.salvageMetrics.hullsUnit", { count: tile.count }) }}
            </span>
          </div>
          <div class="metrics-card__tile__sub">{{ tile.sub }}</div>
        </div>
        <div
          v-if="passRange"
          class="metrics-card__tile"
          data-test="salvage-tile-pass"
        >
          <div class="metrics-card__tile__label">
            {{ t("labels.salvageMetrics.passTime") }}
          </div>
          <div class="metrics-card__tile__value">{{ passRange }}</div>
          <div class="metrics-card__tile__sub">
            {{ t("labels.salvageMetrics.tilePassRange") }}
          </div>
        </div>
      </div>

      <template v-if="salvager.materials.length">
        <div class="metrics-card__section-label">
          {{ t("labels.salvageMetrics.materialsTitle") }}
        </div>
        <SalvageMaterials :materials="salvager.materials" />
      </template>

      <p class="salvage-summary__hint">
        <i class="fa-light fa-circle-info" aria-hidden="true" />
        {{ t("labels.salvageMetrics.overviewHint") }}
        {{ t("labels.salvageMetrics.materialsHint") }}
      </p>
    </PanelBody>
  </Panel>
</template>

<style lang="scss" scoped>
@import "@/shared/components/metricsCard";

.salvage-summary__hint {
  margin: 16px 0 0;
  font-size: 13px;
  color: var(--color-text-dim, #959595);
}
</style>
