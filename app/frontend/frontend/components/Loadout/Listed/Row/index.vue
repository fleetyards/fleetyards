<script lang="ts">
export default {
  name: "ListedLoadoutRow",
};
</script>

<script lang="ts" setup>
import LoadoutOwner from "@/frontend/components/Loadout/Owner/index.vue";
import RowListItem from "@/shared/components/RowListItem/index.vue";
import { type RowListItemBadge } from "@/shared/components/RowListItem/types";
import LazyImage from "@/shared/components/LazyImage/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { type ListedLoadout } from "@/services/fyApi";

type Props = {
  loadout: ListedLoadout;
};

const props = defineProps<Props>();

const { t, toNumber } = useI18n();

const route = useRoute();

const image = computed(
  () =>
    props.loadout.paint?.storeImage?.smallUrl ||
    props.loadout.model.storeImage?.smallUrl ||
    props.loadout.model.storeImage?.url,
);

const badges = computed<RowListItemBadge[]>(() =>
  props.loadout.burstDps
    ? [
        {
          key: "burstDps",
          label: t("labels.loadout.burstDps"),
          value: String(toNumber(props.loadout.burstDps, "integer")),
        },
      ]
    : [],
);
</script>

<template>
  <!-- The ship page opens it in the editor, over the ship it is for. -->
  <RowListItem
    :to="{
      name: 'ship',
      params: { slug: loadout.model.slug },
      query: { loadout: loadout.id },
    }"
    :badges="badges"
    data-test="listed-loadout"
  >
    <template v-if="image" #leading>
      <LazyImage
        :src="image"
        :alt="loadout.model.name"
        class="listed-loadout__image"
      />
    </template>

    <template #name>{{ loadout.name }}</template>

    <template #sub>
      <router-link
        :to="{
          name: route.name as string,
          query: {
            ...route.query,
            page: undefined,
            modelSlugEq: loadout.model.slug,
          },
        }"
        data-test="listed-loadout-ship"
      >
        {{ loadout.model.name }}
      </router-link>
      <LoadoutOwner :owner="loadout.owner" />
      <span v-if="loadout.paint" data-test="listed-loadout-paint">{{
        loadout.paint.name
      }}</span>
    </template>
  </RowListItem>
</template>

<style lang="scss" scoped>
.listed-loadout__image {
  flex: none;
  width: 72px;
  height: 44px;
  border-radius: 6px;
}
</style>
