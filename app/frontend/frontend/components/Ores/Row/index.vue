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
import { type Ore } from "@/services/fyApi";

type Props = {
  ore: Ore;
};

const props = defineProps<Props>();

const { t, toNumber } = useI18n();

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
    value:
      props.ore.resistance == null
        ? "-"
        : String(toNumber(props.ore.resistance * 100, "percent")),
  },
  {
    key: "instability",
    label: t("labels.ore.instability"),
    value:
      props.ore.instability == null
        ? "-"
        : String(toNumber(props.ore.instability)),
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
