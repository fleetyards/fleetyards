<script lang="ts">
export default {
  name: "CompareLoadoutPicker",
};
</script>

<script lang="ts" setup>
import Btn from "@/shared/components/base/Btn/index.vue";
import BtnDropdown from "@/shared/components/base/BtnDropdown/index.vue";
import { BtnSizesEnum } from "@/shared/components/base/Btn/types";
import type { CompareLoadoutChoices } from "@/frontend/composables/useCompareLoadouts";
import { MAX_MODELS } from "@/frontend/components/Compare/constants";
import { compareShipKey } from "@/frontend/utils/compareShip";
import { useI18n } from "@/shared/composables/useI18n";
import type { VehicleLoadout } from "@/services/fyApi";

type Props = {
  slug: string;
  shipName: string;
  // The loadout the column shows, or none for the ship as it comes.
  loadout?: VehicleLoadout;
  choices: CompareLoadoutChoices;
  // Every column of the comparison: a fitting has one at most.
  columns: string[];
};

const props = defineProps<Props>();

const emit = defineEmits<{
  pick: [key: string];
  add: [key: string];
}>();

const { t } = useI18n();

type Choice = { key: string; id?: string; label: string; icon: string };

const stock = computed<Choice>(() => ({
  key: compareShipKey(props.slug),
  label: t("labels.compare.stockLoadout"),
  icon: "fa-light fa-cube",
}));

const asChoice = (loadout: VehicleLoadout, icon: string): Choice => ({
  key: compareShipKey(props.slug, loadout.id),
  id: loadout.id,
  label: loadout.name ?? "",
  icon,
});

const own = computed(() =>
  props.choices.own.map((loadout) =>
    asChoice(loadout, "fa-light fa-screwdriver-wrench"),
  ),
);

const system = computed(() =>
  props.choices.system.map((loadout) => asChoice(loadout, "fa-light fa-award")),
);

const groups = computed(() =>
  [
    { key: "own", label: undefined, choices: [stock.value, ...own.value] },
    {
      key: "system",
      label: t("labels.loadout.system"),
      choices: system.value,
    },
  ].filter((group) => group.choices.length),
);

const available = computed(() => own.value.length + system.value.length > 0);

const isCurrent = (choice: Choice) => choice.id === props.loadout?.id;

const isTaken = (choice: Choice) => props.columns.includes(choice.key);

// What another column of this ship starts with, to be changed there.
const next = computed(() =>
  [stock.value, ...own.value, ...system.value].find(
    (choice) => !isTaken(choice) && !isCurrent(choice),
  ),
);

const canAdd = computed(
  () => !!next.value && props.columns.length < MAX_MODELS,
);
</script>

<template>
  <BtnDropdown
    v-if="available"
    :size="BtnSizesEnum.XS"
    :clip-label="false"
    class="compare-loadout"
    data-test="compare-loadout"
  >
    <template #label>
      <span
        class="compare-loadout__name"
        :aria-label="
          t('labels.compare.loadoutOf', {
            ship: shipName,
            loadout: loadout?.name || stock.label,
          })
        "
      >
        {{ loadout?.name || stock.label }}
      </span>
      <i class="fa-light fa-chevron-down" />
    </template>
    <template v-for="group in groups" :key="group.key">
      <span
        v-if="group.label"
        class="compare-loadout__group"
        role="presentation"
      >
        {{ group.label }}
      </span>
      <Btn
        v-for="choice in group.choices"
        :key="choice.key"
        :active="isCurrent(choice)"
        :disabled="isTaken(choice) && !isCurrent(choice)"
        :data-test="`compare-loadout-${choice.id ?? 'stock'}`"
        @click="!isCurrent(choice) && emit('pick', choice.key)"
      >
        <i :class="choice.icon" />
        <span>{{ choice.label }}</span>
      </Btn>
    </template>
    <hr class="compare-loadout__rule" />
    <Btn
      :disabled="!canAdd"
      data-test="compare-loadout-add"
      @click="next && emit('add', next.key)"
    >
      <i class="fa-light fa-plus" />
      <span>{{ t("actions.compare.addLoadout") }}</span>
    </Btn>
  </BtnDropdown>
</template>

<style lang="scss" scoped>
.compare-loadout {
  max-width: 100%;
}

// Wraps rather than cuts: loadouts of one ship often differ in their last word.
.compare-loadout__name {
  display: -webkit-box;
  overflow: hidden;
  font-size: 0.8125rem;
  line-height: 1.25;
  text-align: left;
  white-space: normal;
  -webkit-box-orient: vertical;
  -webkit-line-clamp: 2;

  // Two lines inside the button's one height.
  @media (max-width: 576px) {
    font-size: 0.6875rem;
    line-height: 1.1;
  }
}

.compare-loadout__group {
  display: block;
  padding: 10px 14px 4px;
  color: var(--color-text-dim);
  font-size: 0.75rem;
}

.compare-loadout__rule {
  margin: 6px 14px;
}
</style>
