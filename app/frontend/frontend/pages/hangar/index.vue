<script lang="ts">
export default {
  name: "HangarPage",
};
</script>

<script lang="ts" setup>
import BetaBadge from "@/shared/components/BetaBadge/index.vue";
import {
  hangarGroupLabels,
  useShipFilterSummary,
} from "@/frontend/composables/useShipFilterSummary";

import DuotoneGlyph from "@/shared/components/DuotoneGlyph/index.vue";
import { SHIP_GLYPH } from "@/shared/glyphs/ships";
import FilteredList from "@/shared/components/FilteredList/index.vue";
import ListToolbar from "@/shared/components/base/ListToolbar/index.vue";
import { useHangarSortFields } from "@/frontend/composables/useHangarSortFields";
import { useVehicleReorder } from "@/frontend/composables/useVehicleReorder";
import GridSkeleton from "@/shared/components/GridSkeleton/index.vue";
import Grid from "@/shared/components/base/Grid/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import PrimaryAction from "@/shared/components/PrimaryAction/index.vue";
import BtnDropdown from "@/shared/components/base/BtnDropdown/index.vue";
import VehiclesTable from "@/frontend/components/Vehicles/Table/index.vue";
import VehiclesListActions from "@/frontend/components/Vehicles/Table/ListActions.vue";
import VehiclePanel from "@/frontend/components/Vehicles/Panel/index.vue";
import HangarEmpty from "@/frontend/components/Hangar/Empty/index.vue";
import HangarTour from "@/frontend/components/Hangar/Tour/index.vue";
import HangarTourExampleShip from "@/frontend/components/Hangar/TourExampleShip/index.vue";
import HangarImportBtn from "@/frontend/components/Hangar/ImportBtn/index.vue";
import HangarSyncBtn from "@/frontend/components/Hangar/SyncBtn/index.vue";
import HangarGameState from "@/frontend/components/Hangar/GameState/index.vue";
import FilterForm from "@/frontend/components/Hangar/FilterForm/index.vue";
import ModelClassLabels from "@/frontend/components/Models/ClassLabels/index.vue";
import GroupLabels from "@/frontend/components/Hangar/GroupLabels/index.vue";
import FleetchartApp from "@/frontend/components/Fleetchart/App/index.vue";
import { HANGAR_GROUPS } from "@/frontend/components/Fleetchart/options";
import { useFleetchartCatalogueShips } from "@/frontend/composables/useFleetchartCatalogueShips";
import ShareBtn from "@/frontend/components/ShareBtn/index.vue";
import { format } from "date-fns";
import Paginator from "@/shared/components/Paginator/index.vue";
import {
  type HangarGroupMetric,
  type HangarGroupPublic,
  FeatureFlagName,
  HangarGroup,
} from "@/services/fyApi";
import { useFeatures } from "@/frontend/composables/useFeatures";
import { useI18n } from "@/shared/composables/useI18n";
import { useComlink } from "@/shared/composables/useComlink";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { useMobile } from "@/shared/composables/useMobile";
import { storeToRefs } from "pinia";
import { useSessionStore } from "@/frontend/stores/session";
import { useHangarStore } from "@/frontend/stores/hangar";
import rsiLogo from "@/images/rsi_logo.png";
import { usePagination } from "@/shared/composables/usePagination";
import {
  FleetchartLayouts,
  useFleetchartStore,
} from "@/shared/stores/fleetchart";
import { useHangarFilters } from "@/frontend/composables/useHangarFilters";
import { useVehicleListFigures } from "@/frontend/composables/useVehicleListFigures";
import { BtnSizesEnum, BtnTonesEnum } from "@/shared/components/base/Btn/types";
import { useSubscription } from "@/shared/composables/useSubscription";
import { HangarChannel } from "@/services/fyCable/channels/HangarChannel";
import { useDebouncedRefresh } from "@/shared/composables/useDebouncedRefresh";
import { useTourAutostart } from "@/shared/composables/useTourAutostart";
import { EmptyVariantsEnum } from "@/shared/components/Empty/types";
import {
  useHangarStats as useHangarStatsQuery,
  useHangar as useHangarQuery,
  useHangarGroups as useHangarGroupsQuery,
  hangarExport as fetchHangarExport,
  hangarLinkExport as fetchHangarLinkExport,
  useDestroyHangar as useDestroyHangarMutation,
  type HangarParams,
} from "@/services/fyApi";
import { AppConfirmTonesEnum } from "@/shared/components/AppConfirm/types";

const { t, toDollar, toUEC, toNumber } = useI18n();

const { isFeatureEnabled } = useFeatures();

const plannerEnabled = computed(() =>
  isFeatureEnabled(FeatureFlagName.HANGAR_PLANNER),
);

const { displayAlert, displayConfirm } = useAppNotifications();

const comlink = useComlink();

const deleting = ref(false);

const highlightedGroup = ref<string>("");

const mobile = useMobile();

const sessionStore = useSessionStore();

const { currentUser } = storeToRefs(sessionStore);

const hangarStore = useHangarStore();

const { detailsVisible, gridView, money, credits } = storeToRefs(hangarStore);

const fleetchartStore = useFleetchartStore();

const fleetchartVisible = computed(() => fleetchartStore.isVisible("hangar"));

const shareTitle = computed(() => t("title.hangar.index"));

const { isFilterSelected, getQuery } = useHangarFilters(async () => {
  await refetch();
});

const hangarQueryParams = computed(() => {
  const params: HangarParams = {
    page: page.value,
    perPage: perPage.value,
    q: getQuery(),
  };

  return params;
});

const { perPage, page, updatePerPage } = usePagination();

const {
  data: vehicles,
  refetch,
  ...asyncStatus
} = useHangarQuery(hangarQueryParams);

const arrangingFleetchart = computed(
  () =>
    fleetchartVisible.value &&
    fleetchartStore.fleetchartLayout("hangar") === FleetchartLayouts.FREE,
);

const {
  data: wholeHangar,
  isSuccess: wholeHangarLoaded,
  refetch: refetchWholeHangar,
} = useHangarQuery(
  computed(() => ({ perPage: "all", q: getQuery() })),
  { query: { enabled: arrangingFleetchart } },
);

// Not waited for: their placements are saved whether or not they have been drawn.
const catalogueShips = useFleetchartCatalogueShips(
  "hangar",
  arrangingFleetchart,
);

const arrangeItems = computed(() => [
  ...(wholeHangar.value?.items || []),
  ...catalogueShips.value,
]);

const hangarStatsQueryParams = computed(() => {
  return { q: getQuery() };
});

const {
  data: hangarStats,
  refetch: refetchStats,
  isFetching: hangarStatsFetching,
} = useHangarStatsQuery(hangarStatsQueryParams);

const {
  data: hangarGroups,
  refetch: refetchGroups,
  isFetched: hangarGroupsFetched,
} = useHangarGroupsQuery();

const fetch = async () => {
  await refetch();

  if (arrangingFleetchart.value) {
    await refetchWholeHangar();
  }

  await refetchStats();
  await refetchGroups();
};

const hangarGroupCounts = computed<HangarGroupMetric[]>(() => {
  if (!hangarStats.value) {
    return [];
  }

  return hangarStats.value.groups;
});

const shareUrl = computed(() => {
  if (!currentUser?.value) {
    return null;
  }

  return currentUser.value.publicHangarUrl;
});

const route = useRoute();

// What the toolbar shows as chosen while the URL names no sort. Unset, the
// server leads with the flagship and then sorts by name -- an order no chip
// stands for, so none is shown as chosen.
const defaultSort = computed(
  () => currentUser?.value?.hangarDefaultSort ?? undefined,
);

const activeSort = computed(() =>
  typeof route.query.s === "string" ? route.query.s : defaultSort.value,
);

const sortFields = useHangarSortFields({ include: activeSort });

const listFigures = useVehicleListFigures(() => activeSort.value);

// Dragging writes the owner's order, so it is only offered while that order is
// the one on screen: under another sort, or with some ships filtered out, a
// drop would land somewhere the user cannot see. The same holds for the moment
// after switching to it -- the list still shows the previous sort's ships until
// the ranked ones arrive, and a drop placed among those would be saved.
const canSort = computed(
  () =>
    activeSort.value === "rank asc" &&
    !isFilterSelected.value &&
    !asyncStatus.isPlaceholderData.value,
);

// Shared by the table's row boxes and the toolbar's select-all box and bulk
// actions above it.
const selected = ref<string[]>([]);

const { orderedVehicles, onSort, moveBy } = useVehicleReorder(
  computed(() => vehicles.value?.items),
  hangarQueryParams,
);

watch(
  () => route.query.q,
  async () => {
    await fetch();
  },
);

const vehicleSaveComlink = ref();
const vehicleDestroyComlink = ref();
const hangarChangeComlink = ref();
const hangarDeleteAllComlink = ref();
const hangarGroupDeleteComlink = ref();
const hangarGroupSaveComlink = ref();
const hangarSyncFinishedComlink = ref();

onMounted(() => {
  vehicleSaveComlink.value = comlink.on("vehicle-save", fetch);
  vehicleDestroyComlink.value = comlink.on("vehicle-destroy", fetch);
  hangarChangeComlink.value = comlink.on("hangar-change", fetch);
  hangarDeleteAllComlink.value = comlink.on("hangar-delete-all", fetch);
  hangarGroupDeleteComlink.value = comlink.on("hangar-group-delete", fetch);
  hangarGroupSaveComlink.value = comlink.on("hangar-group-save", fetch);
  hangarSyncFinishedComlink.value = comlink.on("hangar-sync-finished", fetch);
});

onUnmounted(() => {
  vehicleSaveComlink.value();
  vehicleDestroyComlink.value();
  hangarChangeComlink.value();
  hangarDeleteAllComlink.value();
  hangarGroupDeleteComlink.value();
  hangarGroupSaveComlink.value();
  hangarSyncFinishedComlink.value();
});

const toggleFleetchart = () => {
  fleetchartStore.toggleFleetchart("hangar");
};

const showNewModal = () => {
  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/Vehicles/NewVehiclesModal/index.vue"),
    wide: true,
  });
};

const highlightGroup = (group?: HangarGroup | HangarGroupPublic) => {
  if (!group) {
    highlightedGroup.value = "";
    return;
  }

  highlightedGroup.value = group.id;
};

const refresh = useDebouncedRefresh(fetch);

useSubscription({
  channel: HangarChannel,
  received: refresh,
  // The channel replays nothing it broadcast while the socket was down, so
  // the hangar is read again on the way back rather than waiting for whatever
  // changes next.
  connected: ({ reconnect }) => {
    if (reconnect) {
      refresh();
    }
  },
});

const downloadExport = (exportedData: unknown, suffix: string) => {
  if (!currentUser?.value || !exportedData || !window.URL) {
    displayAlert({ text: t("messages.hangarExport.failure") });
    return;
  }

  const link = document.createElement("a");

  link.href = window.URL.createObjectURL(
    new Blob([JSON.stringify(exportedData, null, 2)], {
      type: "application/json",
    }),
  );

  link.setAttribute(
    "download",
    `fleetyards-${currentUser.value.username}-${suffix}-${format(
      new Date(),
      "yyyy-MM-dd",
    )}.json`,
  );

  document.body.appendChild(link);

  link.click();

  document.body.removeChild(link);
};

const exportJson = async () => {
  if (!currentUser?.value) {
    return;
  }

  downloadExport(await fetchHangarExport(hangarQueryParams), "hangar");
};

const exportHangarLink = async () => {
  if (!currentUser?.value) {
    return;
  }

  downloadExport(await fetchHangarLinkExport(hangarQueryParams), "hangar-link");
};

const showResetIngameModal = () => {
  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/Hangar/ResetIngameModal/index.vue"),
  });
};

const destroyMutation = useDestroyHangarMutation();

const destroyAll = async () => {
  deleting.value = true;

  displayConfirm({
    tone: AppConfirmTonesEnum.DANGER,
    title: t("messages.confirm.hangar.destroyAllTitle"),
    text: t("messages.confirm.hangar.destroyAll"),
    onConfirm: async () => {
      await destroyMutation
        .mutateAsync()
        .then(() => {
          comlink.emit("hangar-delete-all");
        })
        .finally(() => {
          deleting.value = false;
        });
    },
    onClose: () => {
      deleting.value = false;
    },
  });
};

const tourOpen = ref(false);
const showTourExample = computed(
  () =>
    tourOpen.value &&
    !hangarStatsFetching.value &&
    hangarStats.value?.total === 0 &&
    !isFilterSelected.value,
);

const openGuide = () => {
  tourOpen.value = true;
};

// Only new accounts get it pushed on them. A long-standing user whose hangar
// just became empty -- after removing every ship ahead of a re-import -- knows
// the page, and can still start the tour from the menu.
const TOUR_AUTOSTART_ACCOUNT_AGE_DAYS = 30;

const isNewAccount = computed(() => {
  const createdAt = Date.parse(currentUser?.value?.createdAt ?? "");

  return (
    !Number.isNaN(createdAt) &&
    Date.now() - createdAt < TOUR_AUTOSTART_ACCOUNT_AGE_DAYS * 86_400_000
  );
});

// Waits for the groups request to settle as well as the stats: the tour picks
// its steps when it starts, and the groups row is one of them -- but a failed
// request only costs that step, not the tour. A refetch keeps the previous
// stats, so clearing a filter that matched nothing reads as an empty hangar
// until it lands.
useTourAutostart({
  ready: () =>
    !!currentUser?.value?.id &&
    isNewAccount.value &&
    !hangarStore.hasSeenTour(currentUser.value.id) &&
    hangarGroupsFetched.value &&
    !hangarStatsFetching.value &&
    hangarStats.value?.total === 0 &&
    !isFilterSelected.value,
  start: openGuide,
});

const RSI_PLEDGES_URL = "https://robertsspaceindustries.com/account/pledges";

const openDisplayOptionsModal = () => {
  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/Hangar/DisplayOptionsModal/index.vue"),
  });
};
const { activeFilters } = useShipFilterSummary(() =>
  hangarGroupLabels(hangarGroups.value),
);
</script>

<template>
  <Heading hidden>{{ t("headlines.hangar.index") }}</Heading>
  <div class="row">
    <div class="col-12 col-lg-12">
      <div class="hangar-header">
        <div class="hangar-labels">
          <ModelClassLabels
            v-if="hangarStats"
            :count-data="hangarStats.classifications"
            :label="t('labels.classifications')"
            hide-label
            filter-key="classificationIn"
            exclude-filter-key="classificationNotIn"
          />
          <GroupLabels
            v-if="hangarStats && hangarGroups"
            data-tour="hangar-groups"
            :hangar-groups="hangarGroups"
            :hangar-group-counts="hangarGroupCounts"
            :label="t('labels.groups')"
            :editable="true"
            @highlight="highlightGroup"
          />
        </div>
      </div>
      <div v-if="hangarStats && !mobile" class="row">
        <div class="col-12 hangar-metrics metrics-block">
          <div v-if="money" class="metrics-item">
            <div class="metrics-label">
              {{ t("labels.hangarMetrics.totalMoney") }}:
            </div>
            <div class="metrics-value">
              {{ toDollar(hangarStats.metrics.totalMoney) }}
            </div>
          </div>
          <div v-if="credits" class="metrics-item">
            <div class="metrics-label">
              {{ t("labels.hangarMetrics.totalCredits") }}:
            </div>
            <div class="metrics-value">
              <!-- eslint-disable-next-line vue/no-v-html -->
              <span v-html="toUEC(hangarStats.metrics.totalCredits)" />
            </div>
          </div>
          <div class="metrics-item">
            <div class="metrics-label">
              {{ t("labels.hangarMetrics.total") }}:
            </div>
            <div class="metrics-value">
              {{ toNumber(hangarStats.total, "ships") }}
            </div>
          </div>
          <div class="metrics-item">
            <div class="metrics-label">
              {{ t("labels.hangarMetrics.totalCrew") }}:
            </div>
            <div class="metrics-value">
              {{ toNumber(hangarStats.metrics.totalCrew, "people") }}
            </div>
          </div>
          <div class="metrics-item">
            <div class="metrics-label">
              {{ t("labels.hangarMetrics.totalCargo") }}:
            </div>
            <div class="metrics-value">
              {{ toNumber(hangarStats.metrics.totalCargo, "cargo") }}
            </div>
          </div>
          <HangarGameState />
        </div>
      </div>
    </div>
  </div>

  <Teleport v-if="!mobile" to="#header-right">
    <Btn
      :size="BtnSizesEnum.MD"
      :to="{ name: 'hangar-wishlist' }"
      data-tour="hangar-wishlist"
    >
      <i class="fa-duotone fa-wand-sparkles" />
      {{ t("labels.wishlist") }}
      <transition name="fade" mode="out-in" appear>
        <span v-if="hangarStats && hangarStats.wishlistTotal">
          ({{ hangarStats.wishlistTotal }})
        </span>
      </transition>
    </Btn>

    <Btn
      v-if="plannerEnabled"
      :size="BtnSizesEnum.MD"
      :to="{ name: 'hangar-plans' }"
      data-test="hangar-planner-link"
    >
      <i class="fa-duotone fa-compass-drafting" />
      {{ t("nav.hangar.plans") }}
      <BetaBadge :feature="FeatureFlagName.HANGAR_PLANNER" in-control />
    </Btn>

    <Btn
      :size="BtnSizesEnum.MD"
      data-test="fleetchart-link"
      data-tour="hangar-fleetchart"
      @click="toggleFleetchart"
    >
      <DuotoneGlyph :glyph="SHIP_GLYPH" />
      {{ t("labels.fleetchart") }}
    </Btn>

    <Btn
      v-tooltip="t('actions.showGuide')"
      :size="BtnSizesEnum.MD"
      :aria-label="t('actions.showGuide')"
      data-test="hangar-show-guide"
      @click="openGuide"
    >
      <i class="fa-duotone fa-question" />
    </Btn>

    <ShareBtn
      :size="BtnSizesEnum.MD"
      v-if="currentUser && currentUser.publicHangar && shareUrl"
      data-tour="hangar-share"
      :url="shareUrl"
      :title="shareTitle"
      no-label
    />
  </Teleport>

  <FilteredList
    :active-filters="activeFilters"
    key="hangar"
    :hide-loading="fleetchartVisible || !gridView || showTourExample"
    :hide-empty="!gridView || showTourExample"
    :records="orderedVehicles"
    :name="route.name?.toString() || ''"
    :async-status="asyncStatus"
    :is-filter-selected="isFilterSelected"
  >
    <template #actions-right>
      <Btn
        :aria-label="t('actions.models.openTableConfiguration')"
        data-tour="hangar-display"
        @click="openDisplayOptionsModal"
      >
        <i class="fa-duotone fa-sliders" />
      </Btn>
      <HangarSyncBtn :size="BtnSizesEnum.SM" data-tour="hangar-sync" />
      <!-- The page's menu. On a phone it already carries the header's buttons
           too, so it moves up to the header as the page's one menu and the
           toolbar keeps to the list. -->
      <Teleport to="#header-right" :disabled="!mobile">
        <BtnDropdown
          data-tour="hangar-menu"
          :class="{ 'navigation-header-pinned': mobile }"
          :size="mobile ? BtnSizesEnum.MD : undefined"
          :expand-left="mobile"
        >
          <template v-if="mobile">
            <Btn :to="{ name: 'hangar-wishlist' }">
              <i class="fa-duotone fa-wand-sparkles" />
              <span>{{ t("labels.wishlist") }}</span>
            </Btn>

            <Btn v-if="plannerEnabled" :to="{ name: 'hangar-plans' }">
              <i class="fa-duotone fa-compass-drafting" />
              <span>{{ t("nav.hangar.plans") }}</span>
              <BetaBadge :feature="FeatureFlagName.HANGAR_PLANNER" in-control />
            </Btn>

            <Btn data-test="fleetchart-link" @click="toggleFleetchart">
              <DuotoneGlyph :glyph="SHIP_GLYPH" />
              <span>{{ t("labels.fleetchart") }}</span>
            </Btn>

            <hr />

            <ShareBtn
              v-if="currentUser && currentUser.publicHangar && shareUrl"
              :url="shareUrl"
              :title="shareTitle"
              :size="BtnSizesEnum.SM"
            />

            <Btn data-test="hangar-show-guide" @click="openGuide">
              <i class="fa-duotone fa-question" />
              <span>{{ t("actions.showGuide") }}</span>
            </Btn>

            <hr />
          </template>

          <HangarImportBtn :size="BtnSizesEnum.SM" />

          <Btn
            :aria-label="t('nav.hangar.imports')"
            :to="{ name: 'hangar-imports' }"
          >
            <i class="fa-light fa-clock-rotate-left" />
            <span>{{ t("nav.hangar.imports") }}</span>
          </Btn>

          <Btn :href="RSI_PLEDGES_URL" target="_blank">
            <img :src="rsiLogo" />
            <span>{{ t("nav.rsiHangar") }}</span>
          </Btn>

          <hr />

          <Btn :aria-label="t('actions.export')" @click="exportJson">
            <i class="fa-light fa-download" />
            <span>{{ t("actions.export") }}</span>
          </Btn>

          <Btn
            :aria-label="t('actions.exportHangarLink')"
            @click="exportHangarLink"
          >
            <i class="fa-light fa-link" />
            <span>{{ t("actions.exportHangarLink") }}</span>
          </Btn>

          <hr />

          <Btn
            :aria-label="t('actions.hangar.resetIngame.openModal')"
            @click="showResetIngameModal"
          >
            <i class="fa-light fa-arrow-rotate-left" />
            <span>{{ t("actions.hangar.resetIngame.openModal") }}</span>
          </Btn>

          <hr />

          <Btn
            :tone="BtnTonesEnum.DANGER"
            :disabled="deleting"
            :aria-label="t('actions.hangar.destroyAll')"
            @click="destroyAll"
          >
            <i class="fa-light fa-trash" />
            <span>{{ t("actions.hangar.destroyAll") }}</span>
          </Btn>
        </BtnDropdown>
      </Teleport>
    </template>

    <template #filter>
      <FilterForm />
    </template>

    <template v-if="gridView" #skeleton="{ filterVisible }">
      <GridSkeleton :details="detailsVisible" :filter-visible="filterVisible" />
    </template>

    <template #sort>
      <!-- In both views: the custom order has no column heading, so the
           table alone could never switch to it. The table's rows are picked
           from here too; the cards have no boxes to pick them by. -->
      <ListToolbar
        v-model:selected="selected"
        :columns="sortFields"
        :default-sort="defaultSort"
        :selectable="!gridView"
        :record-ids="orderedVehicles.map((vehicle) => vehicle.id)"
        :selection-disabled="asyncStatus.isLoading.value"
      >
        <template #selected-actions>
          <VehiclesListActions
            :selected="selected"
            @reset-selected="selected = []"
          />
        </template>
      </ListToolbar>
    </template>

    <template #default="{ records, loading, filterVisible, emptyVisible }">
      <HangarTourExampleShip v-if="showTourExample" />
      <Grid
        v-else-if="gridView"
        :records="records"
        :filter-visible="filterVisible"
        primary-key="id"
        :sortable="canSort"
        sort-handle=".vehicle-panel-grip"
        @sort="onSort"
      >
        <template #default="{ record }">
          <VehiclePanel
            :vehicle="record"
            :details="detailsVisible"
            :figures="listFigures"
            :editable="true"
            :sortable="canSort"
            :highlight="record.hangarGroupIds.includes(highlightedGroup)"
            @move="(offset) => moveBy(record.id, offset)"
          />
        </template>
      </Grid>

      <VehiclesTable
        v-else
        :loading="loading"
        :empty-visible="emptyVisible"
        :vehicles="orderedVehicles"
        v-model:selected="selected"
        :editable="true"
        :sortable="canSort"
        :selection-controls="false"
        :highlighted-group-id="highlightedGroup"
        @sort="onSort"
        @move="moveBy"
        @open-guide="openGuide"
      />

      <FleetchartApp
        :items="vehicles?.items || []"
        :groups="HANGAR_GROUPS"
        :arrange-items="arrangeItems"
        :arrange-loaded="wholeHangarLoaded"
        namespace="hangar"
        :loading="loading"
        download-name="my-hangar-fleetchart"
      >
        <template #filter>
          <FilterForm />
        </template>
        <template #pagination>
          <Paginator
            :query-result-ref="vehicles"
            :per-page="perPage"
            :size="BtnSizesEnum.SM"
            :update-per-page="updatePerPage"
          />
        </template>
      </FleetchartApp>
    </template>

    <template #pagination-top>
      <Paginator
        :query-result-ref="vehicles"
        :per-page="perPage"
        :update-per-page="updatePerPage"
      />
    </template>

    <template #pagination-bottom>
      <Paginator
        :query-result-ref="vehicles"
        :per-page="perPage"
        :update-per-page="updatePerPage"
      />
    </template>

    <template #empty="{ hideEmpty, emptyVisible }">
      <HangarEmpty
        v-if="!hideEmpty && emptyVisible"
        :variant="EmptyVariantsEnum.BOX"
        guide
        @open-guide="openGuide"
      />
    </template>
  </FilteredList>

  <PrimaryAction
    :label="t('actions.addVehicle')"
    :action="showNewModal"
    data-tour="hangar-add"
  />

  <HangarTour v-model:open="tourOpen" />
</template>
