<script lang="ts">
export default {
  name: "OresPage",
};
</script>

<script lang="ts" setup>
import AsyncData from "@/shared/components/AsyncData.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import BtnGroup from "@/shared/components/base/BtnGroup/index.vue";
import Heading from "@/shared/components/base/Heading/index.vue";
import RowList from "@/shared/components/RowList/index.vue";
import OreRow from "@/frontend/components/Ores/Row/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { MiningCategoryEnum, useOres } from "@/services/fyApi";

const { t } = useI18n();

const route = useRoute();
const router = useRouter();

const CATEGORIES = Object.values(MiningCategoryEnum);

const category = computed(() => {
  const value = route.query.category as MiningCategoryEnum | undefined;

  return value && CATEGORIES.includes(value) ? value : undefined;
});

const select = (value?: MiningCategoryEnum) => {
  void router.replace({ query: { ...route.query, category: value } });
};

const { data: ores, ...asyncStatus } = useOres(
  computed(() => ({ category: category.value })),
);
</script>

<template>
  <Heading hidden>{{ t("headlines.ores.index") }}</Heading>

  <div class="ores-page__filter">
    <BtnGroup segmented :aria-label="t('labels.ore.category')">
      <Btn :active="!category" data-test="ores-category-all" @click="select()">
        {{ t("labels.ore.allCategories") }}
      </Btn>
      <Btn
        v-for="value in CATEGORIES"
        :key="value"
        :active="category === value"
        :data-test="`ores-category-${value}`"
        @click="select(value)"
      >
        {{ t(`labels.ore.categories.${value}`) }}
      </Btn>
    </BtnGroup>
  </div>

  <AsyncData :async-status="asyncStatus">
    <template #resolved>
      <RowList
        :records="ores || []"
        :empty-visible="!ores?.length"
        :empty-name="t('labels.ore.name')"
      >
        <template #default="{ record }">
          <OreRow :ore="record" />
        </template>
      </RowList>
    </template>
  </AsyncData>
</template>

<style lang="scss" scoped>
.ores-page__filter {
  display: flex;
  flex-wrap: wrap;
  margin-bottom: 16px;
}
</style>
