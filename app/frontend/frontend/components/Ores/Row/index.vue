<script lang="ts">
export default {
  name: "OreRow",
};
</script>

<script lang="ts" setup>
import RowListItem from "@/shared/components/RowListItem/index.vue";
import {
  type RowListItemBadge,
  type RowListItemTag,
} from "@/shared/components/RowListItem/types";
import { useI18n } from "@/shared/composables/useI18n";
import { useOreFigures } from "@/frontend/composables/useOreFigures";
import { type Ore } from "@/services/fyApi";

type Props = {
  ore: Ore;
};

const props = defineProps<Props>();

const { t } = useI18n();
const { number, percent } = useOreFigures();

const tags = computed<RowListItemTag[]>(() =>
  props.ore.categories.map((category) => ({
    key: category,
    label: t(`labels.ore.categories.${category}`),
  })),
);

const badges = computed<RowListItemBadge[]>(() => [
  {
    key: "resistance",
    label: t("labels.ore.resistance"),
    value: percent(props.ore.resistance) ?? "-",
  },
  {
    key: "instability",
    label: t("labels.ore.instability"),
    value: number(props.ore.instability) ?? "-",
  },
]);
</script>

<template>
  <RowListItem
    :to="{ name: 'ore', params: { slug: ore.slug } }"
    :tags="tags"
    :badges="badges"
  >
    <template #name>{{ ore.name }}</template>
  </RowListItem>
</template>
