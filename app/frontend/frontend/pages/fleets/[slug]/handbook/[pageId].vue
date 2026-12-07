<script lang="ts">
export default {
  name: "FleetHandbookPageShow",
};
</script>

<script lang="ts" setup>
import BreadCrumbs from "@/shared/components/BreadCrumbs/index.vue";
import { type Crumb } from "@/shared/components/BreadCrumbs/types";
import Heading from "@/shared/components/base/Heading/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import { BtnSizesEnum } from "@/shared/components/base/Btn/types";
import Loader from "@/shared/components/Loader/index.vue";
import Empty from "@/shared/components/Empty/index.vue";
import { EmptyVariantsEnum } from "@/shared/components/Empty/types";
import Markdown from "@/shared/components/Markdown/index.vue";
import { restrictionLabel } from "@/frontend/components/Fleets/Handbook/restriction";
import { useI18n } from "@/shared/composables/useI18n";
import { useComlink } from "@/shared/composables/useComlink";
import {
  type Fleet,
  type FleetMember,
  useFleetHandbookPage,
} from "@/services/fyApi";

type Props = {
  fleet: Fleet;
  membership: FleetMember;
};

const props = defineProps<Props>();

const { t, l } = useI18n();
const comlink = useComlink();
const route = useRoute();
const router = useRouter();

const fleetSlug = computed(() => props.fleet.slug);
const pageId = computed(() => String(route.params.pageId));

const {
  data: page,
  isLoading,
  isError,
} = useFleetHandbookPage(fleetSlug, pageId);

const canManage = computed(
  () => props.membership?.capabilities?.manageHandbook ?? false,
);

const restriction = computed(() =>
  page.value ? restrictionLabel(page.value, t) : undefined,
);

const openEdit = () => {
  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/Fleets/Handbook/PageModal/index.vue"),
    props: { fleet: props.fleet, page: page.value },
  });
};

const offRemoved = ref<() => void>();

onMounted(() => {
  offRemoved.value = comlink.on("fleet-handbook-page-removed", (id) => {
    if (id !== pageId.value) return;

    void router.push({
      name: "fleet-handbook",
      params: { slug: fleetSlug.value },
    });
  });
});

onUnmounted(() => {
  offRemoved.value?.();
});

const crumbs = computed<Crumb[]>(() => [
  {
    to: { name: "fleet", params: { slug: props.fleet.slug } },
    label: props.fleet.name,
  },
  {
    to: { name: "fleet-handbook", params: { slug: props.fleet.slug } },
    label: t("fleetHandbook.headline"),
  },
]);
</script>

<template>
  <BreadCrumbs :crumbs="crumbs" />

  <Loader :loading="isLoading" />

  <template v-if="page">
    <Heading hero size="hero">{{ page.title }}</Heading>

    <p class="fleet-handbook-meta">
      <span v-if="restriction" class="fleet-handbook-meta__restriction">
        <i class="fa-duotone fa-lock" />
        {{ restriction }}
      </span>
      <span>
        {{
          t("fleetHandbook.updatedAt", {
            date: l(page.updatedAt, "datetime.formats.date"),
          })
        }}
      </span>
    </p>

    <Teleport to="#header-right">
      <Btn
        v-if="canManage"
        :size="BtnSizesEnum.MD"
        mobile-icon-only
        data-test="edit-handbook-page"
        @click="openEdit"
      >
        <i class="fa-light fa-pen" />
        {{ t("fleetHandbook.edit") }}
      </Btn>
    </Teleport>

    <div class="fleet-handbook-body">
      <Markdown v-if="page.body" :source="page.body" />
      <p v-else class="fleet-handbook-body__empty">
        {{ t("fleetHandbook.noBody") }}
      </p>
    </div>
  </template>

  <Empty
    v-if="isError && !page"
    :variant="EmptyVariantsEnum.BOX"
    hide-actions
    data-test="fleet-handbook-page-not-found"
  >
    <template #headline>{{ t("fleetHandbook.notFound.headline") }}</template>
    <template #info>
      <p>{{ t("fleetHandbook.notFound.info") }}</p>
    </template>
  </Empty>
</template>

<style lang="scss" scoped>
.fleet-handbook-meta {
  display: flex;
  flex-wrap: wrap;
  gap: 16px;
  margin-top: 0;
  opacity: 0.7;
}

.fleet-handbook-meta__restriction {
  display: inline-flex;
  align-items: center;
  gap: 6px;
}

.fleet-handbook-body {
  max-width: 820px;
}

.fleet-handbook-body__empty {
  opacity: 0.7;
}
</style>
