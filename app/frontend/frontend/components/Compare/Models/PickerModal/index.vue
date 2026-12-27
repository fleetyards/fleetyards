<script lang="ts">
export default {
  name: "CompareModelsPickerModal",
};
</script>

<script lang="ts" setup>
import PickerModal from "@/frontend/components/Models/PickerModal/index.vue";
import { type ModelPickerSelection } from "@/frontend/components/Models/PickerModal/types";
import { MAX_MODELS } from "@/frontend/components/Compare/constants";
import { useCompareModelFilters } from "@/frontend/composables/useCompareModelFilters";
import { parseCompareShip } from "@/frontend/utils/compareShip";
import { useComlink } from "@/shared/composables/useComlink";
import { useI18n } from "@/shared/composables/useI18n";
import { uniq as uniqArray } from "@/shared/utils/Array";

const { t } = useI18n();

const comlink = useComlink();

const { filter, filters } = useCompareModelFilters();

// Read once, at open: the picker adds to the set the page had when it was opened,
// and the query it writes on submit closes the modal with it.
const compared = filters.value.models;

// A ship compared under a loadout is in the set already; its other loadouts are
// added from its own column.
const taken = compared.map((key) => parseCompareShip(key).slug);

const submit = (selection: ModelPickerSelection[]) => {
  // Appended, not sorted: the query carries keys and the table orders its
  // columns by ship name, so sorting here only decided which order the URL
  // happened to carry.
  filter({
    models: [...compared, ...selection.map(({ option }) => option.slug)].filter(
      uniqArray,
    ),
  });

  // The picker reports its selection as unsaved; it has been used.
  comlink.emit("close-modal", true);
};
</script>

<template>
  <PickerModal
    :title="t('modelPicker.compareTitle')"
    :submit-label="t('actions.compare.ships')"
    :max="MAX_MODELS - compared.length"
    :max-hint="t('labels.compare.enough')"
    :taken-slugs="taken"
    :taken-note="t('modelPicker.badges.comparing')"
    @submit="submit"
  />
</template>
