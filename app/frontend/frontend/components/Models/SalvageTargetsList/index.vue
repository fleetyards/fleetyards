<script lang="ts">
export default {
  name: "ModelsSalvageTargetsList",
};
</script>

<script lang="ts" setup>
import ModelSection from "@/frontend/components/Models/Section/index.vue";
import AsyncData from "@/shared/components/AsyncData.vue";
import BaseTable from "@/shared/components/base/Table/index.vue";
import { type BaseTableCol } from "@/shared/components/base/Table/types";
import Btn from "@/shared/components/base/Btn/index.vue";
import BtnGroup from "@/shared/components/base/BtnGroup/index.vue";
import Pill from "@/shared/components/base/Pill/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { useSalvageLabels } from "@/frontend/composables/useSalvageLabels";
import {
  type ModelSalvageTarget,
  SalvageActionEnum,
  useModelSalvageTargets,
} from "@/services/fyApi";

interface Props {
  modelSlug: string;
}

const props = defineProps<Props>();

const { data, ...asyncStatus } = useModelSalvageTargets(props.modelSlug);

const { t } = useI18n();

const { actionLabel, actionVariant, passTime, radius } = useSalvageLabels();

const actions = [
  SalvageActionEnum.DISINTEGRATE,
  SalvageActionEnum.FRACTURE,
  SalvageActionEnum.OUT_OF_REACH,
];

const selected = ref<SalvageActionEnum>(SalvageActionEnum.DISINTEGRATE);

const targets = computed(() => data.value?.targets ?? []);

const counts = computed(() =>
  Object.fromEntries(
    actions.map((action) => [
      action,
      targets.value.filter((target) => target.action === action).length,
    ]),
  ),
);

// Opens on the first group with anything in it, so an arm without one of
// the two fields does not open on an empty table.
watch(
  counts,
  (value) => {
    if (value[selected.value]) return;

    const first = actions.find((action) => value[action]);
    if (first) selected.value = first;
  },
  { immediate: true },
);

// A group nothing falls into has no button: an arm whose fracture field is
// smaller than its disintegration field never fractures anything first.
const groups = computed(() => actions.filter((action) => counts.value[action]));

const summaryKey = computed(() =>
  counts.value[SalvageActionEnum.FRACTURE]
    ? "labels.salvageMetrics.reachSummary"
    : "labels.salvageMetrics.reachSummaryWhole",
);

const visibleTargets = computed(() =>
  targets.value.filter((target) => target.action === selected.value),
);

const isEmpty = computed(
  () =>
    !targets.value.length &&
    (asyncStatus.isSuccess.value || asyncStatus.isError.value),
);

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
  <ModelSection
    v-if="!isEmpty"
    anchor="salvage-reach"
    :model-slug="modelSlug"
    :title="t('labels.salvageMetrics.reachTitle')"
  >
    <AsyncData :async-status="asyncStatus" inline-spinner hide-error>
      <template #resolved>
        <p class="salvage-targets__summary">
          {{
            t(summaryKey, {
              disintegrate: counts[SalvageActionEnum.DISINTEGRATE],
              fracture: counts[SalvageActionEnum.FRACTURE],
              total: targets.length,
            })
          }}
          <template
            v-if="data?.disintegrationMaxRadius && data?.fractureMaxRadius"
          >
            {{
              t("labels.salvageMetrics.reachLimits", {
                disintegration: radius(data.disintegrationMaxRadius),
                fracture: radius(data.fractureMaxRadius),
              })
            }}
          </template>
        </p>
        <div class="salvage-targets__filter">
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
    </AsyncData>
  </ModelSection>
</template>

<style lang="scss" scoped>
.salvage-targets__summary {
  color: color.adjust($text-color, $lightness: -20%);
}

.salvage-targets__filter {
  display: flex;
  flex-wrap: wrap;
  margin-bottom: 1rem;
}
</style>
