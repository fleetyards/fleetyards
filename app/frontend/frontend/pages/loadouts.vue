<script lang="ts">
export default {
  name: "LoadoutsPage",
};
</script>

<script lang="ts" setup>
import Heading from "@/shared/components/base/Heading/index.vue";
import FilteredList from "@/shared/components/FilteredList/index.vue";
import Paginator from "@/shared/components/Paginator/index.vue";
import ListToolbar from "@/shared/components/base/ListToolbar/index.vue";
import RowList from "@/shared/components/RowList/index.vue";
import RowsSkeleton from "@/shared/components/RowsSkeleton/index.vue";
import FilterForm from "@/frontend/components/Loadout/Listed/FilterForm/index.vue";
import ListedLoadoutRow from "@/frontend/components/Loadout/Listed/Row/index.vue";
import { type BaseTableCol } from "@/shared/components/base/Table/types";
import { useI18n } from "@/shared/composables/useI18n";
import { usePagination } from "@/shared/composables/usePagination";
import { useListedLoadoutFilters } from "@/frontend/composables/useListedLoadoutFilters";
import { type ListedLoadout, usePublicLoadouts } from "@/services/fyApi";

const { t } = useI18n();

const { perPage, page, updatePerPage } = usePagination();

const { isFilterSelected, getQuery } = useListedLoadoutFilters(async () => {
  await refetch();
});

const queryParams = computed(() => ({
  page: page.value,
  perPage: perPage.value,
  q: getQuery(),
}));

const {
  data: loadouts,
  refetch,
  ...asyncStatus
} = usePublicLoadouts(queryParams);

const sortFields = computed<BaseTableCol<ListedLoadout>[]>(() => [
  {
    name: "updatedAt",
    label: t("labels.loadout.lastChanged"),
    sortable: true,
  },
  { name: "name", label: t("labels.filters.loadouts.name"), sortable: true },
  {
    name: "modelName",
    label: t("labels.filters.loadouts.ship"),
    sortable: true,
  },
]);
</script>

<template>
  <Heading>
    {{ t("headlines.loadouts") }}
    <template #subHeading>{{ t("labels.loadout.listedIntro") }}</template>
  </Heading>

  <FilteredList
    name="loadouts"
    :records="loadouts?.items || []"
    :async-status="asyncStatus"
    :is-filter-selected="isFilterSelected"
  >
    <template #filter>
      <FilterForm />
    </template>

    <template #pagination-top>
      <Paginator
        :query-result-ref="loadouts"
        :per-page="perPage"
        :update-per-page="updatePerPage"
      />
    </template>

    <template #skeleton="{ count }">
      <RowsSkeleton :count="count" meta trailing />
    </template>

    <template #sort>
      <ListToolbar :columns="sortFields" default-sort="updatedAt desc" />
    </template>

    <template #default="{ records, emptyVisible: listEmpty }">
      <RowList
        :records="records"
        :empty-visible="listEmpty"
        :empty-name="t('headlines.loadouts')"
      >
        <template #default="{ record }">
          <ListedLoadoutRow :loadout="record" />
        </template>
      </RowList>
    </template>

    <template #pagination-bottom>
      <Paginator
        :query-result-ref="loadouts"
        :per-page="perPage"
        :update-per-page="updatePerPage"
      />
    </template>
  </FilteredList>
</template>
