<script lang="ts">
export default {
  name: "ShipDetailFigureStrip",
};
</script>

<script lang="ts" setup>
import {
  type Model,
  useModelPositions as useModelPositionsQuery,
} from "@/services/fyApi";
import {
  ModelStateEnum,
  modelStateMetrics,
} from "@/frontend/composables/useModelStates";
import { useI18n } from "@/shared/composables/useI18n";
import LandingServiceIcons from "@/shared/components/LandingServiceIcons/index.vue";
import { useLandingServiceIcons } from "@/frontend/composables/useLandingServiceIcons";
import { servicingAreaSize } from "@/shared/utils/LandingServices";
import { crewPositionsTooltip } from "@/frontend/utils/crewPositions";
import { onBoardFigures } from "@/frontend/utils/onBoardFigures";

interface Props {
  model: Model;
  state?: ModelStateEnum;
  // The cargo, inventory and landing services are on the page's summary
  // figures already.
  summarized?: boolean;
}

const props = withDefaults(defineProps<Props>(), {
  state: ModelStateEnum.FLIGHT,
  summarized: false,
});

const { t, toNumber } = useI18n();

const stateMetrics = computed(() =>
  modelStateMetrics(props.model, props.state),
);

const { compactIconsFor } = useLandingServiceIcons();

// What a ship landed on it can get, each icon naming its service on hover --
// here only where the page has no summary figures to carry them.
const landingServices = computed(() =>
  props.summarized ? [] : compactIconsFor(props.model.landingServices),
);

// The ship's crew positions, counted, every one with its icon on hover.
const { data: crewPositions } = useModelPositionsQuery(() => props.model.slug);

const crewPositionCount = computed(() => crewPositions.value?.length ?? 0);

const crewPositionsList = computed(() =>
  crewPositionsTooltip(crewPositions.value ?? []),
);

const servicingArea = computed(() => {
  const [area] = props.model.servicingAreas ?? [];

  return area ? servicingAreaSize(area, { toNumber }) : undefined;
});

const maxCargo = computed(
  () => props.model.metrics.maxCargo ?? props.model.metrics.cargo,
);

const cargoNeedsModules = computed(
  () => (maxCargo.value ?? 0) > (props.model.metrics.cargo ?? 0),
);

interface Figure {
  key: string;
  label: string;
  value: string | number;
  unit?: string;
}

// The figures a reader checks first, one per fact, for the state shown.
const figures = computed<Figure[]>(() => {
  const { metrics, crew } = props.model;
  const list: Figure[] = [
    {
      key: "length",
      label: t("model.length"),
      value: toNumber(stateMetrics.value.length || "", "distance"),
    },
    {
      key: "beam",
      label: t("model.beam"),
      value: toNumber(stateMetrics.value.beam || "", "distance"),
    },
    {
      key: "height",
      label: t("model.height"),
      value: toNumber(stateMetrics.value.height || "", "distance"),
    },
    {
      key: "mass",
      label: t("model.mass"),
      value: toNumber(metrics.mass || "", "weight"),
    },
    {
      key: "crew",
      label: t("model.crew"),
      value: crew.value ? toNumber(crew.value) : toNumber(""),
      unit: metrics.beds
        ? `· ${t("model.beds", { count: metrics.beds })}`
        : undefined,
    },
  ];

  if (props.summarized) return list;

  if (metrics.personalInventory) {
    list.push({
      key: "inventory",
      label: t("labels.shipDetail.inventory"),
      value: toNumber(metrics.personalInventory),
      unit: "SCU",
    });
  }

  list.push({
    key: "cargo",
    label: t("model.cargo"),
    value: toNumber(maxCargo.value || "", "integer"),
    unit: cargoNeedsModules.value
      ? `SCU · ${t("model.cargoWithModules")}`
      : "SCU",
  });

  return list;
});
const onBoard = computed(() => onBoardFigures(props.model, t));
</script>

<template>
  <div class="figure-strip">
    <dl
      class="figure-strip__figures"
      :aria-label="t('labels.shipDetail.figures')"
      data-test="ship-detail-figures"
    >
      <div
        v-for="figure in figures"
        :key="figure.key"
        class="figure-strip__figure"
        :data-test="`ship-detail-figure-${figure.key}`"
      >
        <dt class="figure-strip__label">{{ figure.label }}</dt>
        <dd class="figure-strip__value">
          {{ figure.value }}
          <small v-if="figure.unit" class="figure-strip__unit">
            {{ figure.unit }}
          </small>
        </dd>
      </div>
      <div
        v-if="crewPositionCount"
        v-tooltip="{ content: crewPositionsList, html: true }"
        class="figure-strip__figure"
        data-test="ship-detail-figure-crew-positions"
      >
        <dt class="figure-strip__label">
          {{ t("labels.model.crewPositions") }}
        </dt>
        <dd class="figure-strip__value">{{ crewPositionCount }}</dd>
      </div>
      <div
        v-if="landingServices.length"
        v-tooltip="servicingArea"
        class="figure-strip__figure"
        data-test="ship-detail-figure-services"
      >
        <dt class="figure-strip__label">
          {{ t("labels.shipDetail.services") }}
        </dt>
        <dd class="figure-strip__value figure-strip__value--icons">
          <LandingServiceIcons :services="landingServices" />
        </dd>
      </div>
    </dl>
    <div v-if="onBoard.length" class="figure-strip__on-board">
      <span id="ship-detail-on-board" class="figure-strip__label">
        {{ t("labels.shipDetail.onBoard") }}
      </span>
      <dl
        class="figure-strip__items"
        aria-labelledby="ship-detail-on-board"
        data-test="ship-detail-on-board"
      >
        <div
          v-for="item in onBoard"
          :key="item.key"
          v-tooltip="item.hint"
          class="figure-strip__item"
          :data-test="`ship-detail-figure-${item.key}`"
        >
          <dt class="figure-strip__item-label">{{ item.label }}</dt>
          <dd class="figure-strip__item-value">
            {{ item.value }}
            <small v-if="item.unit" class="figure-strip__unit">
              {{ item.unit }}
            </small>
          </dd>
        </div>
      </dl>
    </div>
  </div>
</template>

<style lang="scss" scoped>
// Three to a row on a phone, four on a tablet, all in one row from a desktop
// up.
.figure-strip {
  overflow: hidden;
  border: 1px solid var(--color-edge-soft);
  border-radius: 12px;
  background: rgba(18, 20, 23, 0.82);
}

.figure-strip__figures {
  display: grid;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  margin: 0;
  overflow: hidden;

  @media (min-width: 576px) {
    grid-template-columns: repeat(4, minmax(0, 1fr));
  }

  @media (min-width: map-get($grid-breakpoints, lg)) {
    grid-template-columns: repeat(auto-fit, minmax(110px, 1fr));
  }
}

// The lines right of and below each figure, so a last row with room left still
// has its line above; the strip clips those at its own edge.
.figure-strip__figure {
  min-width: 0;
  padding: 12px 16px;
  border-right: 1px solid var(--color-edge-faint);
  border-bottom: 1px solid var(--color-edge-faint);
  margin: 0 -1px -1px 0;
}

.figure-strip__label {
  font-family: "Orbitron", tahoma, sans-serif;
  font-size: 0.625rem;
  font-weight: 400;
  letter-spacing: 0.16em;
  text-transform: uppercase;
  color: var(--color-text-dim);
}

.figure-strip__value {
  margin: 4px 0 0;
  font-family: "Orbitron", tahoma, sans-serif;
  font-size: 1rem;
  font-weight: 600;
  color: var(--color-lifted);
}

// One row of icons at the height of a figure.
.figure-strip__value--icons {
  --landing-service-icon-size: 18px;

  display: flex;
  flex-wrap: nowrap;
  white-space: nowrap;
}

// Beside the figure, wrapping under it only where a long one -- "SCU · with
// modules" -- runs out of room, never cut short.
.figure-strip__unit {
  font-family: "Open Sans", sans-serif;
  font-size: 0.6875rem;
  font-weight: 600;
  letter-spacing: 0.04em;
  color: var(--color-text-dim);
}

.figure-strip__on-board {
  padding: 12px 16px;
  border-top: 1px solid var(--color-edge-soft);
  container-type: inline-size;
}

// Two columns where the strip has room for the longest item in each.
.figure-strip__items {
  display: grid;
  gap: 4px 40px;
  margin: 6px 0 0;

  @container (min-width: 600px) {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}

.figure-strip__item {
  display: flex;
  gap: 8px;
  align-items: baseline;
  justify-content: space-between;
}

.figure-strip__item-label {
  font-size: 0.8125rem;
  font-weight: 400;
  color: var(--color-text-dim);
}

.figure-strip__item-value {
  margin: 0;
  font-family: "Orbitron", tahoma, sans-serif;
  font-size: 0.8125rem;
  font-weight: 600;
  text-align: right;
  color: var(--color-lifted);
}
</style>
