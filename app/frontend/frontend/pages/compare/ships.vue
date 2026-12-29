<script lang="ts">
export default {
  name: "CompareShipsPage",
};
</script>

<script lang="ts" setup>
import CompareLayout from "@/frontend/components/Compare/Layout/index.vue";
import CompareForm from "@/frontend/components/Compare/Models/Form/index.vue";
import CompareLoadoutPicker from "@/frontend/components/Compare/Models/LoadoutPicker/index.vue";
import Alert from "@/shared/components/base/Alert/index.vue";
import { AlertVariantsEnum } from "@/shared/components/base/Alert/types";
import CompareActions from "@/frontend/components/Compare/Models/Actions/index.vue";
import { useModelSections } from "@/frontend/components/Compare/sections/model";
import { useMedicalSection } from "@/frontend/components/Compare/sections/medical";
import { useLoadoutSections } from "@/frontend/components/Compare/sections/loadout";
import type {
  CompareColumn,
  CompareSection,
} from "@/frontend/components/Compare/types";
import { useI18n } from "@/shared/composables/useI18n";
import { useCompareModelFilters } from "@/frontend/composables/useCompareModelFilters";
import { useCompareShips } from "@/frontend/composables/useCompareShips";
import { useCompareModels } from "@/frontend/composables/useCompareModels";
import { useRememberedCompareSet } from "@/frontend/composables/useCompareSet";
import { parseCompareShip } from "@/frontend/utils/compareShip";
import { uniq as uniqArray } from "@/shared/utils/Array";

const { t } = useI18n();

const { filter, filters } = useCompareModelFilters();

const items = computed(() => filters.value.models.filter(uniqArray));

useRememberedCompareSet("models", items, (next) => filter({ models: next }));

// One detail request per ship rather than the models index. Compare wants more
// of a ship than any list does, and taking it from the index means every list
// carries those fields for rows nobody compares.
//
// No watcher here: the composable tracks the compare set itself and fetches only
// what it has not seen, so adding a fourth ship leaves the three on screen alone.
const {
  models,
  loading: modelsLoading,
  asyncStatus,
} = useCompareModels(() =>
  items.value.map((key) => parseCompareShip(key).slug).filter(uniqArray),
);

const {
  ships,
  hardpointsFor,
  loadoutOf,
  choicesFor,
  missing,
  loading: hardpointsLoading,
} = useCompareShips(items, models);

const { views, base, crew, flight, cargo, weaponRacks, fuel } =
  useModelSections(() => ships.value, hardpointsFor);

const { combat, defense, hull, salvage, mining, systems, utility } =
  useLoadoutSections(() => ships.value, hardpointsFor);

const { medical } = useMedicalSection(ships);

// Combat-forward, then what keeps you alive, then what you carry — the ship page's
// emphasis. Sections that no compared ship has data for drop out on their own.
const sections = computed<CompareSection[]>(() =>
  [
    views.value,
    base.value,
    crew.value,
    flight.value,
    combat.value,
    defense.value,
    hull.value,
    salvage.value,
    mining.value,
    medical.value,
    cargo.value,
    weaponRacks.value,
    fuel.value,
    systems.value,
    utility.value,
  ].filter((section): section is CompareSection => !!section),
);

const columns = computed<CompareColumn[]>(() =>
  ships.value.map((ship) => ({
    key: ship.key,
    name: ship.name,
    subtitle: ship.manufacturer?.name,
    image: loadoutOf(ship.key)?.paint?.storeImage ?? ship.media.storeImage,
    to: { name: "ship", params: { slug: ship.slug } },
  })),
);

const remove = (key: string) => {
  filter({ models: items.value.filter((entry) => entry !== key) });
};

const pickLoadout = (from: string, to: string) => {
  filter({ models: items.value.map((entry) => (entry === from ? to : entry)) });
};

const addColumn = (after: string, key: string) => {
  filter({
    models: items.value.flatMap((entry) =>
      entry === after ? [entry, key] : [entry],
    ),
  });
};
</script>

<template>
  <Heading hidden>{{ t("headlines.compare.ships") }}</Heading>

  <CompareLayout
    :columns="columns"
    :sections="sections"
    :async-status="asyncStatus"
    :loading="hardpointsLoading || (modelsLoading && !!models.length)"
    :empty-title="t('headlines.compare.ships')"
    :empty-info="t('texts.compare.ships.info')"
    :count-label="t('labels.compare.shipCount', { count: ships.length })"
    :remove-label="t('labels.compare.removeModel')"
    @remove="remove"
  >
    <template #add="{ compact }">
      <CompareForm :compact="compact" />
    </template>
    <template #actions>
      <CompareActions :models="models" :columns="items" />
    </template>
    <template #notice>
      <Alert
        v-for="ship in missing"
        :key="ship.key"
        :variant="AlertVariantsEnum.WARNING"
        data-test="compare-loadout-missing"
      >
        {{ t("texts.compare.ships.loadoutMissing", { ship: ship.name }) }}
      </Alert>
    </template>
    <template #column="{ column }">
      <CompareLoadoutPicker
        :slug="parseCompareShip(column.key).slug"
        :ship-name="column.name"
        :loadout="loadoutOf(column.key)"
        :choices="choicesFor(parseCompareShip(column.key).slug)"
        :columns="items"
        @pick="pickLoadout(column.key, $event)"
        @add="addColumn(column.key, $event)"
      />
      <span
        v-if="loadoutOf(column.key)?.paint"
        class="compare-ships__paint"
        data-test="compare-loadout-paint"
      >
        {{ loadoutOf(column.key)?.paint?.name }}
      </span>
    </template>
  </CompareLayout>
</template>

<style lang="scss" scoped>
.compare-ships__paint {
  display: block;
  margin-top: 6px;
  color: var(--color-text-dim);
  font-weight: normal;
  font-size: 0.75rem;
  text-align: end;
}
</style>
