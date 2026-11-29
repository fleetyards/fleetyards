<script lang="ts">
export default {
  name: "ShipDetailHeader",
};
</script>

<script lang="ts" setup>
import { ModelProductionStatusEnum, type Model } from "@/services/fyApi";
import { useI18n } from "@/shared/composables/useI18n";
import { useClampedText } from "@/shared/composables/useClampedText";
import { fociText } from "@/shared/utils/Foci";

interface Props {
  model: Model;
}

const props = defineProps<Props>();

const { t } = useI18n();

const manufacturerLogo = computed(() => {
  const { logo, icon } = props.model.manufacturer ?? {};

  return icon?.smallUrl || icon?.url || logo?.smallUrl || logo?.url;
});

const focus = computed(() => fociText(props.model, t("labels.model.stealth")));

const tags = computed(() =>
  [
    focus.value,
    props.model.metrics.sizeLabel,
    props.model.classificationLabel,
    props.model.ingameOnly ? t("labels.model.ingameOnly") : undefined,
    props.model.canLandOnPlanets === false
      ? t("labels.model.cannotLandOnPlanets")
      : undefined,
  ].filter((tag): tag is string => !!tag),
);

const flightReady = computed(
  () => props.model.productionStatus === ModelProductionStatusEnum.FLIGHT_READY,
);

const descriptionEl = ref<HTMLElement>();

const { expanded, overflows } = useClampedText(descriptionEl, () => [
  props.model.slug,
  props.model.description,
]);

// The text's full height, so opening and closing it ease rather than jump.
// Once open it lets go of the height, so a narrower window that wraps the
// text to more lines does not cut it.
const fullHeight = ref(0);

const settled = ref(false);

const maxHeight = computed(() => {
  if (!expanded.value) return undefined;

  return settled.value ? "none" : `${fullHeight.value}px`;
});

const toggleDescription = () => {
  fullHeight.value = descriptionEl.value?.scrollHeight ?? 0;
  settled.value = false;

  if (!expanded.value) {
    expanded.value = true;
    return;
  }

  // From the height it has now rather than "none", which does not ease.
  requestAnimationFrame(() => {
    expanded.value = false;
  });
};

const descriptionEased = () => {
  settled.value = expanded.value;
};
</script>

<template>
  <header class="ship-header" data-test="ship-detail-header">
    <div class="ship-header__title">
      <img
        v-if="manufacturerLogo"
        :src="manufacturerLogo"
        :alt="model.manufacturer?.name"
        class="ship-header__logo"
      />
      <div>
        <h1 class="ship-header__name" data-test="model-headline">
          {{ model.name }}
        </h1>
        <div class="ship-header__manufacturer">
          <RouterLink
            :to="{ name: 'ships', hash: `#${model.slug}` }"
            class="ship-header__crumb"
          >
            {{ t("nav.ships.index") }}
          </RouterLink>
          <span class="ship-header__crumb-separator" aria-hidden="true">›</span>
          {{ model.manufacturer?.name }}
        </div>
      </div>
    </div>
    <ul v-if="model.productionStatus || tags.length" class="ship-header__tags">
      <li v-if="model.productionStatus" class="ship-header__tag">
        <span
          class="ship-header__dot"
          :class="{ 'ship-header__dot--ready': flightReady }"
          aria-hidden="true"
        />
        {{ t(`labels.model.productionStatus.${model.productionStatus}`) }}
      </li>
      <li v-for="tag in tags" :key="tag" class="ship-header__tag">
        {{ tag }}
      </li>
    </ul>
    <p v-if="model.productionNote" class="ship-header__note">
      {{ model.productionNote }}
    </p>
    <div v-if="model.description" class="ship-header__description">
      <!-- eslint-disable-next-line vue/no-v-html -->
      <p
        ref="descriptionEl"
        :class="{ 'ship-header__text--clamped': !expanded }"
        :style="{ maxHeight }"
        class="ship-header__text"
        v-html="model.description"
        @transitionend="descriptionEased"
      />
    </div>
    <div
      v-if="overflows || expanded || model.lastUpdatedAt"
      class="ship-header__meta"
    >
      <button
        v-if="overflows || expanded"
        type="button"
        :aria-expanded="expanded"
        class="ship-header__more"
        @click="toggleDescription"
      >
        {{ expanded ? t("actions.readLess") : t("actions.readMore") }}
        <i
          class="fa-solid"
          :class="expanded ? 'fa-chevron-up' : 'fa-chevron-down'"
          aria-hidden="true"
        />
      </button>
      <span
        v-if="model.lastUpdatedAt"
        class="ship-header__updated"
        data-test="ship-detail-updated"
      >
        {{ t("model.lastUpdatedAt") }} {{ model.lastUpdatedAtLabel }}
      </span>
    </div>
  </header>
</template>

<style lang="scss" scoped>
// Laid over the 3D model, the header lets drags through wherever it shows no
// text of its own, so the model still turns under it.
.ship-header {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  gap: 10px;
  min-width: 0;
  pointer-events: none;

  > * {
    pointer-events: auto;
  }
}

// The way back to the list, in the manufacturer's line under the name rather
// than on its own above it.
.ship-header__crumb {
  color: inherit;
  text-decoration: none;

  &:hover {
    color: var(--color-lifted);
  }
}

.ship-header__crumb-separator {
  margin: 0 6px;
}

.ship-header__title {
  display: flex;
  align-items: center;
  gap: 16px;
}

.ship-header__logo {
  width: 44px;
  height: 44px;
  object-fit: contain;

  @media (min-width: $desktop-breakpoint) {
    width: 52px;
    height: 52px;
  }
}

.ship-header__name {
  margin: 0;
  font-family: "Orbitron", tahoma, sans-serif;
  font-size: 1.5rem;
  font-weight: 400;
  line-height: 1.1;
  color: var(--color-lifted);

  @media (min-width: $desktop-breakpoint) {
    font-size: 2.25rem;
  }
}

.ship-header__manufacturer {
  margin-top: 4px;
  font-family: "Orbitron", tahoma, sans-serif;
  font-size: 0.625rem;
  letter-spacing: 0.16em;
  text-transform: uppercase;
  color: var(--color-text-dim);

  @media (min-width: $desktop-breakpoint) {
    font-size: 0.75rem;
  }
}

.ship-header__tags {
  display: flex;
  flex-wrap: wrap;
  gap: 6px 8px;
  margin: 0;
  padding: 0;
  list-style: none;
}

.ship-header__tag {
  display: inline-flex;
  align-items: center;
  gap: 7px;
  height: 26px;
  padding: 0 11px;
  border: 1px solid var(--color-edge);
  border-radius: 999px;
  background: rgba(18, 20, 23, 0.6);
  font-family: "Orbitron", tahoma, sans-serif;
  font-size: 0.625rem;
  letter-spacing: 0.16em;
  text-transform: uppercase;
  color: $text-color;
  white-space: nowrap;
}

.ship-header__dot {
  width: 7px;
  height: 7px;
  border-radius: 50%;
  background: $gray-light;

  &--ready {
    background: $success;
  }
}

.ship-header__note {
  max-width: 480px;
  margin: 0;
  font-size: 0.8125rem;
  color: var(--color-text-dim);
  text-shadow: 0 1px 8px rgba(0, 0, 0, 0.9);
}

.ship-header__description {
  max-width: 480px;
}

.ship-header__text {
  margin: 0;
  font-size: 0.95rem;
  line-height: 1.5rem;
  color: $text-color;
  text-shadow: 0 1px 8px rgba(0, 0, 0, 0.9);

  max-height: 3rem;
  overflow: hidden;
  transition: max-height 0.3s ease;

  // Two lines, the second fading out where the text goes on.
  &--clamped {
    mask-image: linear-gradient(to bottom, #000 55%, transparent);
  }

  @media (prefers-reduced-motion: reduce) {
    transition: none;
  }
}

// Across the header, the date against its right edge like the actions under
// it.
.ship-header__meta {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  gap: 4px 16px;
  align-self: stretch;
}

.ship-header__updated {
  margin-left: auto;
  font-size: 0.75rem;
  color: var(--color-text-dim);
  font-variant-numeric: tabular-nums;
  text-shadow: 0 1px 8px rgba(0, 0, 0, 0.9);
}

// In a column of its own beside the stage the text runs its full width; only
// over the stage, on a tablet, does it keep clear of the model.
@media (min-width: $desktop-breakpoint) {
  .ship-header__description {
    max-width: none;
  }
}

// An ultrawide rail has the room for the whole text.
@media (min-width: map-get($grid-breakpoints, xxl)) {
  .ship-header__text {
    max-height: none;
    mask-image: none;
  }

  .ship-header__more {
    display: none;
  }
}

// A quiet toggle under the text it opens, not a button that competes with
// the actions.
.ship-header__more {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  padding: 0;
  border: 0;
  background: none;
  color: var(--color-text-dim);
  font-size: 0.8125rem;
  cursor: pointer;

  i {
    font-size: 0.625rem;
  }

  &:hover {
    color: var(--color-lifted);
  }

  &:focus-visible {
    outline: 1px solid $primary;
    outline-offset: 3px;
    border-radius: 4px;
  }
}
</style>
