<script lang="ts">
export default {
  name: "SalvageTargetsTable",
};
</script>

<script lang="ts" setup>
import BaseTable from "@/shared/components/base/Table/index.vue";
import { type BaseTableCol } from "@/shared/components/base/Table/types";
import Btn from "@/shared/components/base/Btn/index.vue";
import BtnGroup from "@/shared/components/base/BtnGroup/index.vue";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import Pill from "@/shared/components/base/Pill/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { useSalvageLabels } from "@/frontend/composables/useSalvageLabels";
import { type ModelSalvageTarget, SalvageActionEnum } from "@/services/fyApi";

interface Props {
  targets: ModelSalvageTarget[];
}

const props = defineProps<Props>();

const { t } = useI18n();

const { actionLabel, actionVariant, passTime, radius } = useSalvageLabels();

const actions = [
  SalvageActionEnum.DISINTEGRATE,
  SalvageActionEnum.FRACTURE,
  SalvageActionEnum.OUT_OF_REACH,
];

const selected = ref<SalvageActionEnum>(SalvageActionEnum.DISINTEGRATE);

const search = ref<string | null>(null);

const counts = computed(() =>
  Object.fromEntries(
    actions.map((action) => [
      action,
      props.targets.filter((target) => target.action === action).length,
    ]),
  ),
);

// A group nothing falls into has no button: an arm whose fracture field is
// smaller than its disintegration field never fractures anything first.
const groups = computed(() => actions.filter((action) => counts.value[action]));

// Opens on the first group with anything in it, and moves there again when a
// different salvager empties the one that was picked.
watch(
  counts,
  (value) => {
    if (value[selected.value]) return;

    const first = actions.find((action) => value[action]);
    if (first) selected.value = first;
  },
  { immediate: true },
);

const visibleTargets = computed(() => {
  const query = search.value?.trim().toLowerCase();

  return props.targets.filter(
    (target) =>
      target.action === selected.value &&
      (!query || target.name.toLowerCase().includes(query)),
  );
});

const columns = computed<BaseTableCol<ModelSalvageTarget>[]>(() => [
  { name: "name", label: t("labels.salvageMetrics.ship"), flexGrow: 1 },
  {
    name: "hullRadius",
    label: t("labels.salvageMetrics.hullRadius"),
    width: "20%",
    alignment: "right",
  },
  {
    name: "seconds",
    label: t("labels.salvageMetrics.passTime"),
    width: "20%",
    alignment: "right",
  },
]);
</script>

<template>
  <div class="salvage-targets-table__toolbar">
    <BtnGroup segmented>
      <Btn
        v-for="action in groups"
        :key="action"
        :active="selected === action"
        :data-test="`salvage-targets-${action}`"
        @click="selected = action"
      >
        {{ actionLabel(action) }}
        <Pill :variant="actionVariant(action)">
          {{ counts[action] }}
        </Pill>
      </Btn>
    </BtnGroup>
    <FormInput
      v-model="search"
      name="salvage-target-search"
      class="salvage-targets-table__search"
      :placeholder="t('labels.salvageMetrics.search')"
      :label="t('labels.salvageMetrics.search')"
      no-label
      clearable
      standalone
    />
  </div>
  <BaseTable
    :records="visibleTargets"
    primary-key="slug"
    :columns="columns"
    :empty-visible="!visibleTargets.length"
  >
    <template #col-name="{ record }">
      <router-link :to="{ name: 'ship', params: { slug: record.slug } }">
        {{ record.name }}
      </router-link>
    </template>
    <template #col-hullRadius="{ record }">
      {{ radius(record.hullRadius) }}
    </template>
    <template #col-seconds="{ record }">
      {{ passTime(record.seconds) ?? "—" }}
    </template>
  </BaseTable>
</template>

<style lang="scss" scoped>
.salvage-targets-table__toolbar {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  gap: 1rem;
  margin-bottom: 1rem;
}

.salvage-targets-table__search {
  flex: 0 1 280px;
  margin-bottom: 0;
}
</style>
