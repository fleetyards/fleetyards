<script lang="ts">
export default {
  name: "ToolsCargoGridsPage",
};
</script>

<script lang="ts" setup>
import type { LocationQuery, RouteLocationRaw } from "vue-router";
import Heading from "@/shared/components/base/Heading/index.vue";
import ToolsShareBtn from "@/frontend/components/Tools/ShareBtn/index.vue";
import CargoGridsModelsSearch from "@/frontend/components/CargoGrids/Models/Search/index.vue";
import CargoGridViewer from "@/frontend/components/CargoGridViewer/index.vue";
import {
  SHIP_COLORS,
  type ContainerRequest,
  type ShipEntry,
} from "@/frontend/components/CargoGridViewer/constants";
import {
  encodeCargoSets,
  packItems,
  packSet,
  parseCargoSets,
  setsFromCounts,
  type CargoSet,
} from "@/frontend/components/CargoGrids/cargoSets";
import { setsFromStock } from "@/frontend/components/CargoGrids/stockSets";
import Btn from "@/shared/components/base/Btn/index.vue";
import SavedFilters from "@/shared/components/FilteredList/SavedFilters/index.vue";
import type { ListFilterFields } from "@/shared/utils/SavedFilters";
import ViewImage from "@/shared/components/ViewImage/index.vue";
import { LazyImageVariantsEnum } from "@/shared/components/LazyImage/types";
import { useI18n } from "@/shared/composables/useI18n";
import {
  ContainerSizeEnum,
  type ContainerFitQuery,
  useVehicleInventoryStock,
} from "@/services/fyApi";
import {
  BtnSizesEnum,
  BtnTonesEnum,
  BtnVariantsEnum,
} from "@/shared/components/base/Btn/types";
import { useCargoCommodities } from "@/frontend/composables/useCargoCommodities";
import { useCargoItems } from "@/frontend/composables/useCargoItems";
import { useCargoGridShip } from "@/frontend/composables/useCargoGridShip";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { useComlink } from "@/shared/composables/useComlink";
import { useMobile } from "@/shared/composables/useMobile";
import { useSavedQuery } from "@/shared/composables/useSavedQuery";

const { t } = useI18n();
const mobile = useMobile();

const route = useRoute();
const router = useRouter();

const { displayConfirm } = useAppNotifications();

const comlink = useComlink();

// Derived from the schema rather than repeated: ContainerSizeEnum is generated
// from CargoHoldContainerCapacity::CONTAINER_SIZES, so adding a size on the
// Ruby side reaches this page without an edit.
const CONTAINER_SIZE_KEYS = Object.values(ContainerSizeEnum);

const MAX_SHIPS = 4;

// A single ship is spelled `ship`, several `ships`.
const parseSlugs = (query: LocationQuery): string[] => {
  const slugs = query.ships
    ? (query.ships as string).split(",").filter(Boolean)
    : [query.ship as string].filter(Boolean);

  return slugs.slice(0, MAX_SHIPS);
};

const selectedSlugs = ref<string[]>(parseSlugs(route.query));

// Pre-allocate composable slots for each possible ship
const shipSlots = Array.from({ length: MAX_SHIPS }, (_, i) => {
  const slug = computed(() => selectedSlugs.value[i]);
  return useCargoGridShip(slug);
});

const MODULES_PREFIX = "modules.";

// Links used to carry the modules of their only ship without naming it.
const parseModules = (query: LocationQuery, slug: string) => {
  const modules =
    query[`${MODULES_PREFIX}${slug}`] ||
    (parseSlugs(query).length === 1 ? query.modules : undefined);

  return ((modules as string | undefined) ?? "").split(",").filter(Boolean);
};

const applyModules = (query: LocationQuery) => {
  selectedSlugs.value.forEach((slug, idx) => {
    shipSlots[idx].setModuleSlugs(parseModules(query, slug));
  });
};
applyModules(route.query);

const hasModules = computed(() =>
  selectedSlugs.value.some(
    (_, idx) => shipSlots[idx].modulesWithCargo.value.length > 0,
  ),
);

// Build ships array for the unified viewer
// Each ship drawn, by the slot it was picked into: a ship without holds keeps
// its slot and is not drawn.
const drawnShips = computed(() => {
  const result: { slot: number; entry: ShipEntry }[] = [];
  for (let idx = 0; idx < selectedSlugs.value.length; idx++) {
    const slot = shipSlots[idx];
    const model = slot.model.value;
    if (!model) continue;
    const holds = slot.combinedCargoHolds.value;
    if (!holds.length) continue;
    result.push({
      slot: idx,
      entry: {
        name: model.name,
        cargoHolds: holds,
        color: SHIP_COLORS[idx % SHIP_COLORS.length],
        image: slot.angledImage.value,
        route: slot.shipRoute.value,
      },
    });
  }
  return result;
});

const ships = computed(() => drawnShips.value.map(({ entry }) => entry));

const singleShipCargoHolds = computed(() =>
  ships.value.length === 1 ? ships.value[0].cargoHolds : [],
);

const shipsLoading = computed(() =>
  selectedSlugs.value.some((_, idx) => shipSlots[idx].loading.value),
);

// A link from a ship's inventory names the ship whose cargo is to be loaded.
const cargoVehicle = ref(
  typeof route.query.vehicle === "string" ? route.query.vehicle : undefined,
);

// What is to be loaded. A link may arrive with a load already counted out,
// which is what an inventory falls back to.
const linkedSets = parseCargoSets(route.query);
const cargoSets = ref<CargoSet[]>(cargoVehicle.value ? [] : linkedSets);

const { data: vehicleStock, isError: vehicleStockFailed } =
  useVehicleInventoryStock(
    computed(() => cargoVehicle.value ?? ""),
    { query: { enabled: computed(() => !!cargoVehicle.value) } },
  );

const { itemOf, waitingForItem } = useCargoItems(() =>
  cargoSets.value.map(({ item }) => item),
);

const { nameOf, sizesOf, waitingFor } = useCargoCommodities(() =>
  cargoSets.value.map(({ commodity }) => commodity),
);

const packedSets = computed(() =>
  cargoSets.value
    .filter(
      ({ commodity, item }) => !waitingFor(commodity) && !waitingForItem(item),
    )
    .map((set) => ({
      set,
      packed: set.item
        ? packItems(set, itemOf(set.item))
        : packSet(set, sizesOf(set.commodity)),
    })),
);

const loadLabels = computed(() =>
  packedSets.value.map(({ set, packed }) => ({
    name: set.item
      ? (itemOf(set.item)?.name ?? set.item.slug)
      : set.commodity
        ? nameOf(set.commodity)
        : t("labels.cargoGridViewer.load.anyCargo"),
    scu: t("labels.cargoGridViewer.load.total", { scu: packed.scu }),
    containers: packed.parts
      .map(({ size, quantity }) => `${quantity}×${size}`)
      .join(", "),
  })),
);

const requestedContainers = computed<ContainerRequest[]>(() =>
  packedSets.value.flatMap(({ set, packed }) =>
    packed.parts.map((part) => ({ ...part, commodity: set.commodity })),
  ),
);

const containerCount = (size: number) =>
  requestedContainers.value
    .filter((request) => request.size === size)
    .reduce((sum, { quantity }) => sum + quantity, 0);

// The load a hold was filled with, for as long as it is the load on the page.
// Every other change puts a new list in place, which ends it.
const filledSets = shallowRef<CargoSet[]>();

// The load in the shape the picker's query takes. Iterated over the enum: its
// values are the literal keys ContainerFitQuery declares, so this indexes
// without a cast. A filled hold asks nothing of the next ship: offering only
// ships at least as big as the first would hide every smaller one.
const containerFit = computed<ContainerFitQuery>(() => {
  const fit: ContainerFitQuery = {};

  if (filledSets.value && filledSets.value === cargoSets.value) return fit;

  for (const size of CONTAINER_SIZE_KEYS) {
    const quantity = containerCount(Number(size));

    if (quantity > 0) {
      fit[size] = quantity;
    }
  }

  return fit;
});

const full = computed(() => selectedSlugs.value.length >= MAX_SHIPS);

// Everything the page is set to, as its address spells it.
const pageQuery = computed(() => {
  const query: Record<string, string> = {};
  const slugs = selectedSlugs.value;

  if (slugs.length === 1) {
    query.ship = slugs[0];
  } else if (slugs.length > 1) {
    query.ships = slugs.join(",");
  }

  Object.assign(query, encodeCargoSets(cargoSets.value));

  // Per-ship modules
  for (let i = 0; i < slugs.length; i++) {
    const slug = slugs[i];
    const mods = [...shipSlots[i].selectedModuleSlugs.value];
    if (mods.length) {
      query[`${MODULES_PREFIX}${slug}`] = mods.join(",");
    }
  }

  return query;
});

const syncUrl = () => {
  void router.replace({ query: pageQuery.value });
};

useSavedQuery(() => pageQuery.value);

const SAVED_FIELDS: ListFilterFields = {
  keys: ["ship", "ships", "cargo", "containers"],
  listKeys: [],
  keyPrefixes: [MODULES_PREFIX],
};

// The page reads its address only once, so a saved set is put on the page and
// the address follows.
const applySaved = async (to: RouteLocationRaw) => {
  const { query } = router.resolve(to);

  selectedSlugs.value = parseSlugs(query);
  cargoSets.value = parseCargoSets(query);

  // A slot drops its modules when its ship changes.
  await nextTick();
  applyModules(query);
  syncUrl();
};

watch(cargoSets, () => syncUrl());

// The hold takes whichever containers its largest bay does.
const maxContainerSize = computed(() => {
  const sizes = ships.value.flatMap((ship) =>
    ship.cargoHolds.map((hold) => hold.maxContainerSize?.size || 32),
  );

  return sizes.length ? Math.max(...sizes) : undefined;
});

watch(
  [cargoVehicle, vehicleStock, vehicleStockFailed, shipsLoading],
  ([vehicle, stock, failed, loading]) => {
    if (!vehicle || loading || !(stock || failed)) return;

    cargoSets.value = stock
      ? setsFromStock(stock, maxContainerSize.value)
      : linkedSets;
    cargoVehicle.value = undefined;
  },
  { immediate: true },
);

const openLoad = () => {
  const [ship] = ships.value;

  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/CargoGrids/LoadModal/index.vue"),
    props: {
      sets: cargoSets.value,
      maxSize: maxContainerSize.value,
      capacity:
        ships.value.length === 1
          ? {
              ship: ship.name,
              scu: ship.cargoHolds.reduce(
                (sum, hold) => sum + hold.capacity,
                0,
              ),
            }
          : undefined,
      onLoad: (sets: CargoSet[]) => {
        cargoSets.value = sets;
      },
    },
    wide: true,
  });
};

const shipSearch = ref<string>("");

/**
 * Opens the shared ship picker, carrying the load over as its
 * container filter - the ships worth offering are the ones that can take it. The
 * filter is editable in the modal, and widening it there leaves the page's counts
 * alone.
 */
const openPicker = () => {
  comlink.emit("open-modal", {
    component: () =>
      import("@/frontend/components/CargoGrids/Models/PickerModal/index.vue"),
    props: {
      taken: selectedSlugs.value,
      max: MAX_SHIPS,
      containerFit: containerFit.value,
      initialSearch: shipSearch.value.trim(),
    },
    wide: true,
  });
};

// The picker sizes its own cap from what was free when it opened, so the ceiling
// and the duplicates are checked again here - a link opened in the meantime, or a
// ship removed behind the modal, moves both.
const addShips = (slugs: string[]) => {
  const next = [...selectedSlugs.value];

  for (const slug of slugs) {
    if (next.length >= MAX_SHIPS || next.includes(slug)) continue;

    next.push(slug);
  }

  selectedSlugs.value = next;
  shipSearch.value = "";
  syncUrl();
};

const offModelsPicked = ref<() => void>();

onMounted(() => {
  offModelsPicked.value = comlink.on("cargo-grids-models-picked", addShips);
});

onUnmounted(() => {
  offModelsPicked.value?.();
});

const removeShip = (index: number) => {
  const next = [...selectedSlugs.value];
  next.splice(index, 1);
  selectedSlugs.value = next;
  syncUrl();
};

const handleToggleModule = (slotIndex: number, moduleSlug: string) => {
  shipSlots[slotIndex].toggleModule(moduleSlug);
  syncUrl();
};

const handleFillGreedy = (slotIndex: number) => {
  cargoSets.value = setsFromCounts(shipSlots[slotIndex].getGreedyFillCounts());
  filledSets.value = cargoSets.value;
};

// The first ship picked with nothing to load comes filled, so it shows what it
// carries rather than an empty hold.
const fillFirstShip = ref(
  !cargoVehicle.value && !linkedSets.length && selectedSlugs.value.length > 0,
);

watch(selectedSlugs, (slugs, previous) => {
  if (!previous.length && slugs.length && !cargoSets.value.length) {
    fillFirstShip.value = true;
  }
});

watch(
  [fillFirstShip, shipSlots[0].ready],
  ([pending, ready]) => {
    if (!pending || !ready) return;

    fillFirstShip.value = false;
    if (!cargoSets.value.length) handleFillGreedy(0);
  },
  { immediate: true },
);

// Filling a hold replaces the whole load, so what someone entered is not
// thrown away without asking.
const confirmFill = (slotIndex: number) => {
  if (!cargoSets.value.length) {
    handleFillGreedy(slotIndex);
    return;
  }

  displayConfirm({
    text: t("messages.cargoGridViewer.confirmFill"),
    confirmText: t("labels.cargoGridViewer.fillHold"),
    onConfirm: () => handleFillGreedy(slotIndex),
  });
};

const clearCargo = () => {
  cargoSets.value = [];
};

const doResetFilters = () => {
  cargoSets.value = [];
  selectedSlugs.value = [];
  syncUrl();
};

const resetFilters = () => {
  displayConfirm({
    text: t("messages.cargoGridViewer.confirmReset"),
    onConfirm: doResetFilters,
  });
};
</script>

<template>
  <div class="cargo-grids-page">
    <Heading hero>{{ t(`headlines.${route.meta.title}`) }}</Heading>

    <div class="row toolbar">
      <div class="col-12 col-lg-8">
        <div class="ship-selector-row" data-test="ship-entries">
          <CargoGridsModelsSearch
            v-model="shipSearch"
            class="ship-search"
            :taken="selectedSlugs"
            :container-fit="containerFit"
            :disabled="full"
            @add="addShips([$event])"
            @browse="openPicker"
          />
          <!-- The tooltip hangs on the wrapper, not the button: a disabled
               button dispatches no pointer events, so the one case that has
               something to say could never say it. -->
          <div
            v-tooltip="
              full ? t('labels.cargoGridViewer.enoughShips') : undefined
            "
          >
            <Btn
              :disabled="full"
              data-test="cargo-grid-add-ships"
              @click="openPicker"
            >
              <i class="fa-light fa-plus" />
              {{ t("labels.cargoGridViewer.addShip") }}
            </Btn>
          </div>
          <Btn data-test="cargo-grid-load" @click="openLoad">
            <i class="fa-light fa-boxes-stacked" />
            {{
              cargoSets.length
                ? t("labels.cargoGridViewer.load.edit")
                : t("labels.cargoGridViewer.load.add")
            }}
          </Btn>
          <Btn
            v-if="cargoSets.length"
            data-test="cargo-grid-clear-load"
            @click="clearCargo"
          >
            <i class="fa-light fa-trash" />
            {{ t("labels.cargoGridViewer.load.clear") }}
          </Btn>
          <SavedFilters
            :fields="SAVED_FIELDS"
            :current-query="pageQuery"
            :navigate="applySaved"
          />
          <ToolsShareBtn :query="pageQuery" />
          <Btn
            v-if="selectedSlugs.length > 0 || cargoSets.length > 0"
            v-tooltip="t('actions.reset')"
            data-test="reset-filters"
            @click="resetFilters"
          >
            <i class="fa-light fa-undo" />
          </Btn>
        </div>

        <div v-if="loadLabels.length" class="load-sets">
          <Btn
            v-for="(label, idx) in loadLabels"
            :key="idx"
            :variant="BtnVariantsEnum.GHOST"
            data-test="cargo-grid-load-set"
            @click="openLoad"
          >
            {{ label.name }} {{ label.scu }}
            <span class="load-sets__containers">{{ label.containers }}</span>
          </Btn>
        </div>

        <div v-if="hasModules" class="ship-modules">
          <template v-for="(slug, idx) in selectedSlugs" :key="slug">
            <template v-if="shipSlots[idx].modulesWithCargo.value.length">
              <span
                class="ship-entry__name"
                :style="{
                  color: SHIP_COLORS[idx % SHIP_COLORS.length],
                }"
              >
                {{ shipSlots[idx].model.value?.name }}
              </span>
              <Btn
                v-for="mod in shipSlots[idx].modulesWithCargo.value"
                :key="mod.id"
                :active="shipSlots[idx].selectedModuleSlugs.value.has(mod.slug)"
                @click="handleToggleModule(idx, mod.slug)"
              >
                {{ mod.name }}
              </Btn>
            </template>
          </template>
        </div>
      </div>
      <div v-if="selectedSlugs.length" class="col-12 col-lg-4">
        <div class="ship-infos">
          <div
            v-for="(slug, idx) in selectedSlugs"
            :key="slug"
            class="ship-info"
          >
            <router-link
              v-if="shipSlots[idx].angledImage.value"
              :to="shipSlots[idx].shipRoute.value || {}"
              class="ship-info__picture"
              tabindex="-1"
              aria-hidden="true"
            >
              <ViewImage
                :image="shipSlots[idx].angledImage.value"
                size="medium"
                alt=""
                :variant="LazyImageVariantsEnum.WIDE"
                transparent
                without-fallback
                class="ship-info__image"
              />
            </router-link>
            <div class="ship-info__caption">
              <router-link
                :to="shipSlots[idx].shipRoute.value || {}"
                class="ship-info__name"
                :style="{
                  color: SHIP_COLORS[idx % SHIP_COLORS.length],
                }"
              >
                {{ shipSlots[idx].model.value?.name || slug }}
              </router-link>
              <Btn
                v-tooltip="t('actions.remove')"
                :size="mobile ? BtnSizesEnum.SM : BtnSizesEnum.XS"
                :tone="BtnTonesEnum.DANGER"
                :aria-label="t('actions.remove')"
                :data-test="`remove-ship-${idx}`"
                @click="removeShip(idx)"
              >
                <i class="fa-light fa-times" />
              </Btn>
            </div>
          </div>
        </div>
      </div>
    </div>

    <!-- Unified cargo grid viewer -->
    <div v-if="ships.length" class="row cargo-grids-page__viewer">
      <div class="col-12">
        <CargoGridViewer
          :cargo-holds="singleShipCargoHolds"
          :ships="ships"
          :container-requests="requestedContainers"
          @fill-hold="confirmFill(drawnShips[$event].slot)"
        />
      </div>
    </div>

    <!-- Preview mode: containers without ship -->
    <div
      v-else-if="requestedContainers.length && !shipsLoading"
      class="row cargo-grids-page__viewer"
    >
      <div class="col-12">
        <CargoGridViewer
          :cargo-holds="[]"
          :container-requests="requestedContainers"
        />
      </div>
    </div>
  </div>
</template>

<style lang="scss" scoped>
@import "./cargo-grids.scss";
</style>
