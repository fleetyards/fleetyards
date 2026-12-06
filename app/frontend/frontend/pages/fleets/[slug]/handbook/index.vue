<script lang="ts">
export default {
  name: "FleetHandbookPage",
};
</script>

<script lang="ts" setup>
import BreadCrumbs from "@/shared/components/BreadCrumbs/index.vue";
import { type Crumb } from "@/shared/components/BreadCrumbs/types";
import Heading from "@/shared/components/base/Heading/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import {
  BtnSizesEnum,
  BtnVariantsEnum,
} from "@/shared/components/base/Btn/types";
import Loader from "@/shared/components/Loader/index.vue";
import Empty from "@/shared/components/Empty/index.vue";
import { EmptyVariantsEnum } from "@/shared/components/Empty/types";
import RowList from "@/shared/components/RowList/index.vue";
import RowListItem from "@/shared/components/RowListItem/index.vue";
import { restrictionLabel } from "@/frontend/components/Fleets/Handbook/restriction";
import { useI18n } from "@/shared/composables/useI18n";
import { useComlink } from "@/shared/composables/useComlink";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import {
  type Fleet,
  type FleetHandbookPageRef,
  type FleetMember,
  useFleetHandbookPages,
  useMoveFleetHandbookPage,
} from "@/services/fyApi";

type Props = {
  fleet: Fleet;
  membership: FleetMember;
};

const props = defineProps<Props>();

const { t } = useI18n();
const comlink = useComlink();
const { displayAlert } = useAppNotifications();

const fleetSlug = computed(() => props.fleet.slug);

const canManage = computed(
  () => props.membership?.capabilities?.manageHandbook ?? false,
);

const { data, isLoading, refetch } = useFleetHandbookPages(fleetSlug);

const pages = computed(() => data.value?.items ?? []);

const badgesFor = (page: FleetHandbookPageRef) => {
  const label = restrictionLabel(page, t);

  return label ? [{ key: "restriction", value: label }] : [];
};

const moveMutation = useMoveFleetHandbookPage();

// One move at a time: the next position is counted from the list, which is
// stale until the refetch after the previous move lands.
const moving = ref(false);

const move = async (page: FleetHandbookPageRef, offset: number) => {
  const position = pages.value.indexOf(page) + offset;

  moving.value = true;

  try {
    await moveMutation.mutateAsync({
      fleetSlug: fleetSlug.value,
      id: page.id,
      data: { position },
    });
  } catch {
    displayAlert({ text: t("fleetHandbook.messages.moveFailed") });
  }

  await refetch();
  moving.value = false;
};

const openCreate = () => {
  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/Fleets/Handbook/PageModal/index.vue"),
    props: { fleet: props.fleet },
  });
};

const crumbs = computed<Crumb[]>(() => [
  {
    to: { name: "fleet", params: { slug: props.fleet.slug } },
    label: props.fleet.name,
  },
]);
</script>

<template>
  <BreadCrumbs :crumbs="crumbs" />

  <Heading hero size="hero">
    {{ t("fleetHandbook.headline") }}
  </Heading>

  <p class="fleet-handbook-intro">{{ t("fleetHandbook.intro") }}</p>

  <Teleport to="#header-right">
    <Btn
      v-if="canManage"
      :size="BtnSizesEnum.MD"
      mobile-icon-only
      data-test="create-handbook-page"
      @click="openCreate"
    >
      <i class="fa-light fa-plus" />
      {{ t("fleetHandbook.create") }}
    </Btn>
  </Teleport>

  <Loader :loading="isLoading" />

  <RowList
    v-if="pages.length"
    :records="pages"
    data-test="fleet-handbook-pages"
  >
    <template #default="{ record }">
      <RowListItem
        :to="{
          name: 'fleet-handbook-page',
          params: { slug: fleet.slug, pageId: record.id },
        }"
        :badges="badgesFor(record)"
        data-test="fleet-handbook-page-row"
      >
        <template v-if="canManage" #leading>
          <div class="fleet-handbook-order">
            <Btn
              :variant="BtnVariantsEnum.BARE"
              :size="BtnSizesEnum.SM"
              :disabled="moving || pages.indexOf(record) === 0"
              :aria-label="t('fleetHandbook.actions.moveUp')"
              @click="move(record, -1)"
            >
              <i class="fa-light fa-arrow-up" />
            </Btn>
            <Btn
              :variant="BtnVariantsEnum.BARE"
              :size="BtnSizesEnum.SM"
              :disabled="moving || pages.indexOf(record) === pages.length - 1"
              :aria-label="t('fleetHandbook.actions.moveDown')"
              @click="move(record, 1)"
            >
              <i class="fa-light fa-arrow-down" />
            </Btn>
          </div>
        </template>
        <template #name>{{ record.title }}</template>
      </RowListItem>
    </template>
  </RowList>

  <Empty
    v-if="!isLoading && !pages.length"
    :variant="EmptyVariantsEnum.BOX"
    hide-actions
    data-test="fleet-handbook-empty"
  >
    <template #headline>
      {{ t("fleetHandbook.empty.headline") }}
    </template>

    <template #info>
      <p>{{ t("fleetHandbook.empty.info") }}</p>
      <Btn v-if="canManage" @click="openCreate">
        <i class="fa-light fa-plus" />
        <span>{{ t("fleetHandbook.create") }}</span>
      </Btn>
    </template>
  </Empty>
</template>

<style lang="scss" scoped>
.fleet-handbook-intro {
  max-width: 640px;
  margin-top: 0;
}

.fleet-handbook-order {
  display: flex;
  gap: 4px;
}
</style>
