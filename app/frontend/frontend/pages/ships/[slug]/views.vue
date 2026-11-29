<script lang="ts">
export default {
  name: "ShipViewsPage",
};
</script>

<script lang="ts" setup>
import BreadCrumbs from "@/shared/components/BreadCrumbs/index.vue";
import { type Crumb } from "@/shared/components/BreadCrumbs/types";
import FleetchartImages from "@/frontend/components/Models/FleetchartImages/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { useMetaInfo } from "@/shared/composables/useMetaInfo";
import { type ModelExtended } from "@/services/fyApi";
import { useModelsStore } from "@/frontend/stores/models";
import {
  type ModelStateEnum,
  useModelStates,
} from "@/frontend/composables/useModelStates";
import { storeToRefs } from "pinia";

interface Props {
  model: ModelExtended;
}

const props = defineProps<Props>();

const { t } = useI18n();

const { updateMetaInfo } = useMetaInfo();

const modelsStore = useModelsStore();

const { modelState } = storeToRefs(modelsStore);

const { resolveState } = useModelStates(() => props.model);

// The state picked on the ship's page, as far as this ship has it.
const activeState = computed(() => resolveState(modelState.value));

const setModelState = (state: ModelStateEnum) => {
  modelsStore.setModelState(state);
};

const metaTitle = computed(() =>
  t("title.shipViews", { name: props.model.name }),
);

const crumbs = computed<Crumb[]>(() => [
  {
    to: { name: "ships", hash: `#${props.model.slug}` },
    label: t("nav.ships.index"),
  },
  {
    to: { name: "ship", params: { slug: props.model.slug } },
    label: props.model.name,
  },
]);

const updateTitle = () => {
  updateMetaInfo({
    title: metaTitle.value,
    description: props.model.description ?? undefined,
    image: props.model.media.storeImage?.largeUrl,
    type: "article",
  });
};

onMounted(updateTitle);

watch(() => props.model.slug, updateTitle);
</script>

<template>
  <div class="row">
    <div class="col-12">
      <BreadCrumbs :crumbs="crumbs" />
      <h1>{{ metaTitle }}</h1>
    </div>
  </div>
  <FleetchartImages
    :model="model"
    :state="activeState"
    data-test="ship-views"
    @update:state="setModelState"
  />
</template>
