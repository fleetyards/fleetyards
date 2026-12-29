<script lang="ts">
export default {
  name: "ModelBaseMetrics",
};
</script>

<script lang="ts" setup>
import MetricsCard from "@/frontend/components/Models/MetricsCard/index.vue";
import { type Model, StorageContainerKindEnum } from "@/services/fyApi";
import { useI18n } from "@/shared/composables/useI18n";
import { useComlink } from "@/shared/composables/useComlink";
import LandingServiceIcons from "@/shared/components/LandingServiceIcons/index.vue";
import { useLandingServiceIcons } from "@/frontend/composables/useLandingServiceIcons";
import { fabricatorFigure } from "@/frontend/utils/fabricator";
import { medicalBedsFigure } from "@/frontend/utils/medicalBeds";
import {
  servicingAreaLabel,
  servicingAreaSize,
} from "@/shared/utils/LandingServices";
import {
  ModelStateEnum,
  modelStateMetrics,
} from "@/frontend/composables/useModelStates";

const { t, toNumber, toDollar, toUEC } = useI18n();

const comlink = useComlink();

type Props = {
  model: Model;
  state?: ModelStateEnum;
};

const props = withDefaults(defineProps<Props>(), {
  state: ModelStateEnum.FLIGHT,
});

const soldAt = computed(() => props.model.availability.soldAt);
const rentalAt = computed(() => props.model.availability.rentalAt);

// One figure per tile, the selected state's. The chip in the card head is what
// says which state it is -- a second figure in parentheses is not how the site
// reads a dimension.
const stateMetrics = computed(() =>
  modelStateMetrics(props.model, props.state),
);

const displayLength = computed(() => stateMetrics.value.length);

const displayBeam = computed(() => stateMetrics.value.beam);

const displayHeight = computed(() => stateMetrics.value.height);

const maxCargo = computed(
  () => props.model.metrics.maxCargo ?? props.model.metrics.cargo,
);

const cargoNeedsModules = computed(
  () => (maxCargo.value ?? 0) > (props.model.metrics.cargo ?? 0),
);

// What a mining or salvage ship holds beside its cargo grids: ore pods and the
// scraped material's tank are not cargo space, so they sit in brackets after
// it rather than in the figure.
const additionalStorage = computed(() =>
  Object.values(StorageContainerKindEnum)
    .map((kind) => ({
      kind,
      capacity: (props.model.storageContainers || [])
        .filter((container) => container.kind === kind)
        .reduce((sum, container) => sum + (container.capacity || 0), 0),
    }))
    .filter((storage) => storage.capacity > 0),
);

const medicalBeds = computed(() => medicalBedsFigure(props.model.metrics, t));

const fabricator = computed(() =>
  fabricatorFigure(props.model.metrics.fabricator, t),
);

const { iconsFor } = useLandingServiceIcons();

const landingServices = computed(() => iconsFor(props.model.landingServices));

// Where on the ship the services apply. A ship landed anywhere else on it gets
// none of them.
const servicingAreas = computed(() => props.model.servicingAreas ?? []);

const hasPrice = computed(
  () => !!props.model.price || !!props.model.pledgePrice,
);

const openAvailability = () => {
  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/AvailabilityModal/index.vue"),
    props: {
      soldAt: soldAt.value,
      rentalAt: rentalAt.value,
    },
  });
};
</script>

<template>
  <MetricsCard :title="t('labels.metrics.base')" class="base-panel">
    <template #head>
      <span
        v-if="state !== ModelStateEnum.FLIGHT"
        class="base-panel__chip"
        data-test="model-state-chip"
      >
        {{ t(`labels.model.state.${state}`) }}
      </span>
      <span
        v-if="model.ingameOnly"
        class="base-panel__chip"
        data-test="model-ingame-only-chip"
      >
        {{ t("labels.model.ingameOnly") }}
      </span>
      <!-- Strictly false: a payload cached before the field existed carries
           no value, and that is not a ship that can't land. -->
      <span
        v-if="model.canLandOnPlanets === false"
        class="base-panel__chip"
        data-test="model-cannot-land-chip"
      >
        {{ t("labels.model.cannotLandOnPlanets") }}
      </span>
      <span v-if="model.metrics.sizeLabel" class="base-panel__chip">
        {{ model.metrics.sizeLabel }}
      </span>
      <span v-if="model.classificationLabel" class="base-panel__chip">
        {{ model.classificationLabel }}
      </span>
    </template>

    <div class="metrics-card__hero base-panel__hero">
      <div class="metrics-card__tile">
        <div class="metrics-card__tile__label">{{ t("model.length") }}</div>
        <div class="metrics-card__tile__value">
          {{ toNumber(displayLength || "", "distance") }}
        </div>
      </div>
      <div class="metrics-card__tile">
        <div class="metrics-card__tile__label">{{ t("model.beam") }}</div>
        <div class="metrics-card__tile__value">
          {{ toNumber(displayBeam || "", "distance") }}
        </div>
      </div>
      <div class="metrics-card__tile">
        <div class="metrics-card__tile__label">{{ t("model.height") }}</div>
        <div class="metrics-card__tile__value">
          {{ toNumber(displayHeight || "", "distance") }}
        </div>
      </div>
      <div class="metrics-card__tile">
        <div class="metrics-card__tile__label">{{ t("model.mass") }}</div>
        <div class="metrics-card__tile__value">
          {{ toNumber(model.metrics.mass || "", "weight") }}
        </div>
      </div>
      <div class="metrics-card__tile">
        <div class="metrics-card__tile__label">{{ t("model.crew") }}</div>
        <div class="metrics-card__tile__value">
          {{ toNumber(model.crew.value || "", "people") }}
          <span
            v-if="model.metrics.beds"
            class="metrics-card__tile__unit"
            data-test="model-beds"
          >
            · {{ t("model.beds", { count: model.metrics.beds }) }}
          </span>
        </div>
      </div>
      <div class="metrics-card__tile">
        <div class="metrics-card__tile__label">{{ t("model.cargo") }}</div>
        <div class="metrics-card__tile__value">
          {{ toNumber(maxCargo || "", "integer") }}
          <span class="metrics-card__tile__unit">SCU</span>
          <span
            v-if="additionalStorage.length"
            class="metrics-card__tile__unit"
            data-test="model-additional-storage"
          >
            ({{
              additionalStorage
                .map((storage) =>
                  t(`model.additionalStorage.${storage.kind}`, {
                    capacity: toNumber(storage.capacity),
                  }),
                )
                .join(", ")
            }})
          </span>
          <span
            v-if="cargoNeedsModules"
            class="metrics-card__tile__unit"
            data-test="model-cargo-with-modules"
          >
            · {{ t("model.cargoWithModules") }}
          </span>
        </div>
      </div>
      <div v-if="model.metrics.personalInventory" class="metrics-card__tile">
        <div class="metrics-card__tile__label">
          {{ t("model.personalInventory") }}
        </div>
        <div class="metrics-card__tile__value">
          {{ toNumber(model.metrics.personalInventory) }}
          <span class="metrics-card__tile__unit">SCU</span>
        </div>
      </div>
      <div
        v-if="medicalBeds"
        class="metrics-card__tile"
        data-test="model-medical-beds"
      >
        <div class="metrics-card__tile__label">
          {{ t("model.medicalBeds") }}
        </div>
        <div class="metrics-card__tile__value">
          {{ medicalBeds.value }}
          <span v-if="medicalBeds.viaModule" class="metrics-card__tile__unit">
            {{ medicalBeds.viaModule }}
          </span>
        </div>
      </div>
      <div
        v-if="model.metrics.ejectionSeats"
        class="metrics-card__tile"
        data-test="model-ejection-seats"
      >
        <div class="metrics-card__tile__label">
          {{ t("model.ejectionSeats") }}
        </div>
        <div class="metrics-card__tile__value">
          {{ model.metrics.ejectionSeats }}
        </div>
      </div>
      <div
        v-if="fabricator"
        v-tooltip="fabricator.hint"
        class="metrics-card__tile"
        data-test="model-fabricator"
      >
        <div class="metrics-card__tile__label">
          {{ t("model.fabricator") }}
        </div>
        <div class="metrics-card__tile__value">
          {{ fabricator.value }}
          <span v-if="fabricator.unit" class="metrics-card__tile__unit">
            {{ fabricator.unit }}
          </span>
        </div>
      </div>
    </div>

    <template v-if="landingServices.length">
      <div class="metrics-card__section-label">
        {{ t("model.landingServices") }}
      </div>
      <div class="base-panel__services" data-test="model-landing-services">
        <LandingServiceIcons :services="landingServices" with-labels />
      </div>
      <div
        v-if="servicingAreas.length"
        class="metrics-card__rows"
        data-test="model-servicing-areas"
      >
        <div
          v-for="(area, index) in servicingAreas"
          :key="area.key"
          class="metrics-card__row"
        >
          <span class="metrics-card__row__label">
            {{ servicingAreaLabel(area, index + 1, { t }) }}
          </span>
          <span class="metrics-card__row__value">
            {{ servicingAreaSize(area, { toNumber }) }}
          </span>
        </div>
      </div>
    </template>

    <template v-if="hasPrice">
      <div class="metrics-card__section-label">
        {{ t("labels.base.price") }}
      </div>
      <div class="metrics-card__rows metrics-card__rows--split">
        <div v-if="model.price" class="metrics-card__row">
          <span class="metrics-card__row__label">
            {{ t("labels.base.priceInGame") }}
          </span>
          <!-- eslint-disable vue/no-v-html -->
          <span
            v-tooltip="{ content: toUEC(model.price), html: true }"
            class="metrics-card__row__value"
            v-html="toUEC(model.price)"
          />
          <!-- eslint-enable vue/no-v-html -->
        </div>
        <div v-if="model.pledgePrice" class="metrics-card__row">
          <span class="metrics-card__row__label">
            {{ t("labels.base.pricePledge") }}
          </span>
          <span class="metrics-card__row__value">
            {{ toDollar(model.pledgePrice) }}
          </span>
        </div>
      </div>
    </template>

    <div class="metrics-card__actions">
      <button
        type="button"
        class="metrics-card__toggle"
        @click="openAvailability"
      >
        {{ t("labels.base.availability") }}
      </button>
    </div>

    <div v-if="model.lastUpdatedAt" class="metrics-card__footer">
      <span class="base-panel__updated">
        <span class="base-panel__updated-label">
          {{ t("model.lastUpdatedAt") }}
        </span>
        {{ model.lastUpdatedAtLabel }}
      </span>
    </div>
  </MetricsCard>
</template>

<style lang="scss" scoped>
@import "@/shared/components/metricsCard";

.base-panel {
  &__services {
    margin-bottom: 12px;
    --landing-service-icon-size: 24px;
  }

  // Three dimensions, then pairs: six tracks so the first row splits in three
  // and the others in two. A ship may lack its own inventory, medical
  // beds or ejection seats, and a tile left without a pair takes its row.
  &__hero {
    display: grid;
    grid-template-columns: repeat(6, 1fr);

    .metrics-card__tile {
      grid-column: span 3;
      padding: 12px 14px;

      &:nth-child(-n + 3) {
        grid-column: span 2;
      }

      &:last-child:nth-child(even) {
        grid-column: span 6;
      }
    }

    .metrics-card__tile__value {
      font-size: 0.9375rem;
    }
  }

  &__chip {
    font-family: "Orbitron", tahoma, sans-serif;
    font-size: 0.6875rem;
    letter-spacing: 0.14em;
    text-transform: uppercase;
    color: $gray-light;
    border: 1px solid rgba($gray-light, 0.4);
    border-radius: 999px;
    padding: 4px 11px;
    white-space: nowrap;
  }

  // Not `__hint`: that is sized for the explanatory sentences the other cards
  // end on, and this is a value people actually read off the card.
  &__updated {
    font-size: 0.8125rem;
    color: $text-color;
    font-variant-numeric: tabular-nums;

    &-label {
      color: $gray-light;
    }
  }
}
</style>
