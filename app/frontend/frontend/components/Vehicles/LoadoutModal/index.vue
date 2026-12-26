<script lang="ts">
export default {
  name: "VehicleLoadoutModal",
};
</script>

<script lang="ts" setup>
import LoadoutOwner from "@/frontend/components/Loadout/Owner/index.vue";
import LoadoutContracts from "@/frontend/components/Loadout/Contracts/index.vue";
import BetaBadge from "@/shared/components/BetaBadge/index.vue";
import { categoryIcon } from "@/frontend/components/Models/Hardpoints/categoryIcon";
import type { LoadoutSocketSlot } from "@/frontend/components/Loadout/Socket/types";
import { useForm } from "vee-validate";
import Btn from "@/shared/components/base/Btn/index.vue";
import CartAddLoadout from "@/frontend/components/Cart/AddLoadout/index.vue";
import { nonStockFittedItems } from "@/frontend/utils/loadoutCartItems";
import {
  BtnSizesEnum,
  BtnTypesEnum,
  BtnVariantsEnum,
} from "@/shared/components/base/Btn/types";
import Modal from "@/shared/components/AppModal/Inner/index.vue";
import AsyncData from "@/shared/components/AsyncData.vue";
import Loader from "@/shared/components/Loader/index.vue";
import Alert from "@/shared/components/base/Alert/index.vue";
import {
  AlertSizesEnum,
  AlertVariantsEnum,
} from "@/shared/components/base/Alert/types";
import { useLoadoutProblems } from "@/frontend/composables/useLoadoutProblems";
import { useLoadoutPlanners } from "@/frontend/composables/useLoadoutPlanners";
import { AppConfirmTonesEnum } from "@/shared/components/AppConfirm/types";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import FormToggle from "@/shared/components/base/FormToggle/index.vue";
import SavedIndicator from "@/shared/components/base/SavedIndicator/index.vue";
import FormTabs from "@/shared/components/base/FormTabs/index.vue";
import FormTab from "@/shared/components/base/FormTabs/Tab/index.vue";
import SocketBoard from "@/frontend/components/Loadout/SocketBoard/index.vue";
import Picker from "@/frontend/components/Loadout/Picker/index.vue";
import Comparison from "./Comparison/index.vue";
import ComponentComparison from "./ComponentComparison/index.vue";
import PaintTab from "./Paint/index.vue";
import Crafter from "@/frontend/components/Blueprints/Crafter/index.vue";
import type { CraftedPart } from "@/frontend/composables/craftedComponent";
import { useCraftedRecipes } from "@/frontend/composables/useCraftedRecipes";
import { loadoutCandidates } from "@/frontend/composables/ownedComponents";
import { useSessionStore } from "@/frontend/stores/session";
import LoadoutMetrics from "./Metrics/index.vue";
import LoadoutChanges from "@/frontend/components/Loadout/Changes/index.vue";
import LoadoutPreview from "@/frontend/components/Loadout/Preview/index.vue";
import LoadoutServicingAreas from "@/frontend/components/Loadout/ServicingAreas/index.vue";
import Collapsed from "@/shared/components/Collapsed.vue";
import { previewSlotsFromFitting } from "@/frontend/utils/loadoutPreview";
import { useHoloShareInsets } from "@/frontend/composables/useHoloShareInsets";
import { VehicleLoadoutTabsEnum } from "./types";
import { moduleSlots } from "./moduleSlots";
import { useI18n } from "@/shared/composables/useI18n";
import { useComlink } from "@/shared/composables/useComlink";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { firstErrorMessageFrom } from "@/shared/utils/ApiErrors";
import { useLoadoutDiff } from "@/frontend/composables/useLoadoutDiff";
import { useModuleSockets } from "@/frontend/composables/useModuleSockets";
import {
  COMPONENT_TABS,
  type ComponentTab,
  craftingKey,
  EMPTIED,
  loadoutValues,
  slotName,
  stockModuleValues,
  stockModules,
  useComponentFitting,
} from "@/frontend/composables/useComponentFitting";
import { useMobile } from "@/shared/composables/useMobile";
import {
  FeatureFlagName,
  type Vehicle,
  type VehicleLoadout,
  type VehicleLoadoutItemCraftedInput,
  type VehicleLoadoutItemInput,
  ModelProductionStatusEnum,
  VehicleLoadoutItemTypeEnum,
  VehicleLoadoutKindEnum,
  useHangarOwnedComponents,
  useHardpointLoadoutOptions,
  HardpointSourceEnum,
  useModelHardpoints,
  useModelLoadoutSlots,
  useModelPaints,
  useModelSystemLoadoutProblems,
  useModelSystemLoadoutSlots,
  usePublicLoadoutProblems,
  usePublicLoadoutSlots,
  useModelModules as useModelModulesQuery,
  type ModelLoadoutPreviewServicingArea,
} from "@/services/fyApi";
import {
  type LoadoutModel,
  useLoadoutTarget,
} from "@/frontend/composables/useLoadoutTarget";
import {
  type LoadoutDraft,
  useLoadoutDraftStore,
} from "@/frontend/stores/loadoutDraft";
import {
  type SourceLoadout,
  isListedLoadout,
} from "@/frontend/composables/useSystemLoadouts";
import { useRedirectBackStore } from "@/shared/stores/redirectBack";

type Props = {
  // The ship in the hangar the loadout is for, or, without one, the model on
  // its own: anybody can fit it, and a signed-in reader save it as theirs.
  vehicle?: Vehicle;
  model?: LoadoutModel;
  // A fitting picked before signing in, to save now.
  draft?: LoadoutDraft;
  editable?: boolean;
  tab?: VehicleLoadoutTabsEnum;
  // The saved fleetyards loadout to edit. Without one the editor opens the
  // active fleetyards loadout, or a new one.
  loadoutId?: string;
  newLoadout?: boolean;
  // A fitting the game ships or another player listed, to start a loadout of
  // the reader's own from.
  basedOn?: SourceLoadout;
};

const props = withDefaults(defineProps<Props>(), {
  vehicle: undefined,
  model: undefined,
  draft: undefined,
  editable: false,
  tab: undefined,
  loadoutId: undefined,
  newLoadout: false,
  basedOn: undefined,
});

const { t } = useI18n();

/**
 * One fleetyards loadout: its name and what is fitted, slot path by slot path.
 * What the ship owns is edited on the vehicle, not here; this only reads it to
 * know what can be fitted.
 */
type LoadoutValues = {
  loadoutName: string;
  // On a saved loadout both are saved the moment they are switched, apart from
  // the fitting; on a new one they go with its first save. Fields either way,
  // which the change detection leaves out.
  loadoutPublic: boolean;
  loadoutListed: boolean;
  loadoutActive: boolean;
  // A build planned on another site, which a new loadout can be instead of a
  // fitting of its own.
  linkUrl: string;
  fittedModules: Record<string, string>;
  // Only parts that differ from the slot's stock one: a slot left alone keeps
  // the part it came with.
  fittedComponents: Record<string, string>;
  // How the crafted parts were crafted, by slot path -- a crafted stock part
  // included, which `fittedComponents` leaves out.
  craftedComponents: Record<string, CraftedPart>;
  // The paint a ship wears while flying the loadout, or none for its own.
  paintId: string;
};

const target = useLoadoutTarget(
  () => props.vehicle,
  () => props.model,
  () => props.editable,
);

const loadoutsData = target.loadouts;
const loadoutsPending = target.loadoutsPending;

const editedLoadout = computed(() => {
  if (props.newLoadout || props.basedOn) {
    return undefined;
  }

  if (props.loadoutId) {
    return (loadoutsData.value || []).find(
      (loadout) => loadout.id === props.loadoutId,
    );
  }

  const active = target.activeLoadout.value;
  if (active?.kind === VehicleLoadoutKindEnum.FLEETYARDS && !active.system) {
    // The ship carries a shorter one, without the switches only its owner sees.
    return (
      loadoutsData.value?.find((loadout) => loadout.id === active.id) ?? active
    );
  }

  // A linked build is active: the ship's own loadout is still the one to
  // edit, or every save would start another beside it.
  return (loadoutsData.value || [])
    .filter((loadout) => loadout.kind === VehicleLoadoutKindEnum.FLEETYARDS)
    .sort((a, b) => b.updatedAt.localeCompare(a.updatedAt))[0];
});

// Until the list is in, a save could not tell an edit from a new loadout.
const loadoutPending = computed(
  () =>
    props.editable &&
    !props.newLoadout &&
    !props.basedOn &&
    loadoutsPending.value,
);

// The modules the ship comes with, by slot, once its module list is in: a
// slot the loadout fits nothing in holds its stock module, as the ship does.
const stockModuleSlots = ref<Record<string, string>>({});

const listedSource = computed(() =>
  isListedLoadout(props.basedOn) ? props.basedOn : undefined,
);

const systemSource = computed(() =>
  listedSource.value ? undefined : props.basedOn,
);

// What a player cannot fit is left out of a copy from the start, so the copy on
// screen is the one a save writes: parts only the game fits, or parts of
// another player's loadout that a new build no longer takes.
const { data: gameOnlyProblems, isLoading: gameOnlyLoading } =
  useModelSystemLoadoutProblems(
    () => target.model.value?.slug ?? "",
    () => systemSource.value?.id ?? "",
    { query: { enabled: () => !!systemSource.value && !!target.model.value } },
  );

const { data: listedProblems, isLoading: listedProblemsLoading } =
  usePublicLoadoutProblems(() => listedSource.value?.id ?? "", {
    query: { enabled: () => !!listedSource.value },
  });

const leftOutParts = computed(
  () =>
    (listedSource.value ? listedProblems.value : gameOnlyProblems.value) ?? [],
);

const copiedItems = () => {
  const left = new Set(leftOutParts.value.map((part) => part.slotPath));

  return props.basedOn?.items.filter((item) => !left.has(item.slotPath));
};

const isListed = (loadout?: object) =>
  !!loadout && "listed" in loadout && loadout.listed === true;

const savedValues = (): LoadoutValues => {
  const { modules, components, crafted } = props.draft
    ? {
        modules: props.draft.fittedModules,
        components: props.draft.fittedComponents,
        crafted: props.draft.craftedComponents,
      }
    : loadoutValues(editedLoadout.value?.items ?? copiedItems());

  return {
    loadoutName:
      editedLoadout.value?.name ??
      props.draft?.name ??
      props.basedOn?.name ??
      "",
    // A new loadout starts private, as the server makes it, and the ship's
    // default when it has none yet.
    loadoutPublic: editedLoadout.value?.public ?? false,
    loadoutListed: isListed(editedLoadout.value),
    loadoutActive:
      editedLoadout.value?.active ??
      (target.onShip.value && !target.activeLoadout.value),
    linkUrl: editedLoadout.value?.url ?? "",
    fittedModules: { ...stockModuleSlots.value, ...modules },
    fittedComponents: components,
    craftedComponents: crafted,
    paintId:
      (props.draft
        ? props.draft.paintId
        : (editedLoadout.value ?? props.basedOn)?.paint?.id) ?? "",
  };
};

const {
  defineField,
  handleSubmit,
  resetForm,
  resetField,
  setFieldValue,
  isFieldDirty,
} = useForm<LoadoutValues>({
  initialValues: savedValues(),
});

// Against the loadout as saved: the fitting, its name, its link. Undoing a
// pick undoes the change. A saved loadout's switches are saved as they are
// switched, so they never wait on the save; a new one's go with its first
// save, and count until then.
const INSTANT_FIELDS: (keyof LoadoutValues)[] = [
  "loadoutPublic",
  "loadoutListed",
  "loadoutActive",
];

const changed = computed(() =>
  (Object.keys(savedValues()) as (keyof LoadoutValues)[])
    .filter((field) => !(editedLoadout.value && INSTANT_FIELDS.includes(field)))
    .some((field) => isFieldDirty(field)),
);

/**
 * Re-seeds the fields rather than the initial values, which vee-validate has
 * already copied by this point: reassigning those did nothing at all, so the
 * modal kept answering for whichever ship it was first opened for.
 *
 * A pending choice wins over the refresh, or a background refetch of the hangar
 * would discard what you had just picked and not yet saved.
 *
 * Forced, because a plain reset merges: a slot the new values no longer hold
 * would keep its old part, and a save would send it.
 */
watch(
  [
    () => props.vehicle,
    () => props.model,
    () => editedLoadout.value?.updatedAt,
    () => isListed(editedLoadout.value),
    leftOutParts,
  ],
  () => {
    if (changed.value) {
      return;
    }

    resetForm({ values: savedValues() }, { force: true });
  },
);

const [fittedModules] = defineField("fittedModules");

const [fittedComponents] = defineField("fittedComponents");

const [craftedComponents] = defineField("craftedComponents");

const [paintId] = defineField("paintId");

const [loadoutName] = defineField("loadoutName");

const [loadoutPublic] = defineField("loadoutPublic");

const [loadoutListed] = defineField("loadoutListed");

const [loadoutActive] = defineField("loadoutActive");

const [linkUrl] = defineField("linkUrl");

// A new loadout can be a link to a build planned elsewhere instead of a
// fitting: the footer switches the modal to the link alone and back.
const linkMode = ref(false);

// A saved loadout keeps the kind it was made as.
const linking = computed(() =>
  editedLoadout.value
    ? editedLoadout.value.kind === VehicleLoadoutKindEnum.LINK
    : linkMode.value,
);

const linkMissing = computed(() => linking.value && !linkUrl.value?.trim());

const { erkulUrl, spviewerUrl } = useLoadoutPlanners(() => target.model.value);

const loadoutProblems = useLoadoutProblems(
  () => props.vehicle?.id,
  () => editedLoadout.value?.id,
  () => props.editable,
);

// The refused items the fitting still holds: picking something else for the
// slot settles one, and a save takes out the rest.
const refusedItems = computed(() =>
  loadoutProblems.problems.value.filter((problem) => {
    if (problem.itemType === VehicleLoadoutItemTypeEnum.MODEL_MODULE) {
      return fittedModules.value?.[problem.slotPath] === problem.itemId;
    }

    const held = fittedComponents.value?.[problem.slotPath];
    return problem.itemType === VehicleLoadoutItemTypeEnum.EMPTY
      ? held === EMPTIED
      : held === problem.itemId;
  }),
);

const model = target.model;

const modelSlug = computed(() => model.value?.slug ?? "");

const { data: modulesData, ...modulesAsyncStatus } =
  useModelModulesQuery(modelSlug);

const modules = computed(() => modulesData.value?.items ?? []);

// At once too: a module list already cached when the modal opens never
// changes, and its first values were taken before it was read.
watch(
  modules,
  (list) => {
    stockModuleSlots.value = stockModuleValues(list);
    if (!changed.value) resetForm({ values: savedValues() }, { force: true });
  },
  { immediate: true },
);

const flightReady = computed(
  () =>
    model.value?.productionStatus === ModelProductionStatusEnum.FLIGHT_READY,
);

const fittedModuleIds = computed(() =>
  Object.values(fittedModules.value || {}),
);

// Below this the picker opens under the socket it fills rather than beside the
// board, where a phone has no room for it.
const mobile = useMobile();

const fitting = useComponentFitting();
fitting.restore(props.draft?.known);

const { data: hullSlots, ...hullSlotsAsyncStatus } = useModelLoadoutSlots(
  modelSlug,
  { query: { enabled: flightReady } },
);

// The saved loadout's own tree names the parts fitted in it, and the slots a
// swapped-in part brings.
const savedSlots = target.savedSlots(() => editedLoadout.value?.id);

watch(hullSlots, (slots) => fitting.learn(slots), { immediate: true });
watch(savedSlots, (slots) => fitting.learn(slots), { immediate: true });

const { data: basedOnSlots, isLoading: basedOnLoading } =
  useModelSystemLoadoutSlots(modelSlug, () => systemSource.value?.id ?? "", {
    query: { enabled: () => !!systemSource.value && !!modelSlug.value },
  });

const { data: listedSlots, isLoading: listedSlotsLoading } =
  usePublicLoadoutSlots(() => listedSource.value?.id ?? "", {
    query: { enabled: () => !!listedSource.value },
  });

watch(basedOnSlots, (slots) => fitting.learn(slots), { immediate: true });
watch(listedSlots, (slots) => fitting.learn(slots), { immediate: true });
watch(
  modulesData,
  (data) =>
    fitting.learnModules(data?.items ?? [], data?.craftableComponentIds),
  { immediate: true },
);

// Opening on a ship, until its slots and modules are in: one loader in the
// middle of the editor rather than one at the start of a tab.
const initialising = computed(
  () =>
    loadoutPending.value ||
    basedOnLoading.value ||
    gameOnlyLoading.value ||
    listedSlotsLoading.value ||
    listedProblemsLoading.value ||
    (flightReady.value &&
      (hullSlotsAsyncStatus.isPending.value ||
        modulesAsyncStatus.isPending.value)),
);

const componentTree = computed(() =>
  fitting.resolve(
    hullSlots.value ?? [],
    {
      ...(fittedModules.value || {}),
      ...(fittedComponents.value || {}),
    },
    craftedComponents.value || {},
  ),
);

// What stands fitted now, saved or not, so the cart gets what is on screen.
const cartItems = computed(() => nonStockFittedItems(componentTree.value));

// The open row's slots and the pointed one's: a stacked row stands for each of
// its members.
const previewSlots = computed(() =>
  previewSlotsFromFitting(componentTree.value, [
    ...(activeKind.value === "component" ? activeMembers.value : []),
    ...(activeKind.value === "module" && activeSlot.value
      ? [activeSlot.value]
      : []),
    ...pointedMembers.value,
  ]),
);

// The ship's holo takes the angled render's place behind the controls.
const previewShown = ref(false);

const previewAbsent = ref(false);

// The render only once it is clear no holo will take its place, so the one
// never flashes up before the other.
const renderShown = computed(
  () => (!!model.value && !flightReady.value) || previewAbsent.value,
);

// The figures put away: room to see the ship, and with a holo, to zoom it.
const inspecting = ref(false);

// A drag on the panel's empty room reaches the holo only while one is there to
// turn, and not over a tab whose data failed: its error page has its own links.
const seeThrough = computed(
  () =>
    previewShown.value &&
    !modulesAsyncStatus.isError.value &&
    !hullSlotsAsyncStatus.isError.value,
);

// Where the ship services the ships landed in it, drawn on the holo on demand.
const servicingAreas = ref<ModelLoadoutPreviewServicingArea[]>([]);
const servicingAreasShown = ref(false);
const pointedArea = ref<string>();

// A row taken away under the pointer never says it was left.
watch([servicingAreas, servicingAreasShown, previewShown], () => {
  pointedArea.value = undefined;
});

const servicingAreasToggleLabel = computed(() =>
  servicingAreasShown.value
    ? t("actions.vehicleLoadout.hideServicingAreas")
    : t("actions.vehicleLoadout.showServicingAreas"),
);

// The cargo grids and doors the holo has, offered once it says so.
const overlays = ref({ cargoGrids: false, doors: false });
const cargoGridsShown = ref(false);
const doorsOpen = ref(false);

const cargoGridsToggleLabel = computed(() =>
  cargoGridsShown.value
    ? t("actions.holoViewer.cargo.disable")
    : t("actions.holoViewer.cargo.enable"),
);

const doorsToggleLabel = computed(() =>
  doorsOpen.value
    ? t("actions.holoViewer.doors.disable")
    : t("actions.holoViewer.doors.enable"),
);

const figuresToggleLabel = computed(() =>
  inspecting.value
    ? t("actions.vehicleLoadout.showFigures")
    : t("actions.vehicleLoadout.hideFigures"),
);

// The saved fitting's recipes as well as the edited one's, so the changes
// against the save read both as crafted.
useCraftedRecipes(fitting, () => [
  ...Object.values(savedValues().craftedComponents),
  ...Object.values(craftedComponents.value || {}),
]);

const SYSTEM_TAB_IDS = [
  "radar",
  "coolers",
  "lifeSupport",
  "powerPlants",
  "shields",
];

const TAB_ICONS: Record<string, string> = {
  radar: "radar",
  coolers: "cooler",
  lifeSupport: "lifesupport",
  powerPlants: "powerplant",
  shields: "shieldgenerator",
  quantumDrives: "quantumdrive",
  flightBlades: "controller",
  missiles: "missile_racks",
  weapons: "weapons",
  auxiliary: "tractor_beams",
};

const componentTab = (tab: ComponentTab) => ({
  ...tab,
  label: t(`labels.vehicleLoadout.tabs.${tab.id}`),
  icon: categoryIcon(TAB_ICONS[tab.id]),
  groups: loadoutProblems.markRefused(
    fitting.groups(componentTree.value, tab, {
      fittedOnly: !props.editable,
      saved: props.editable ? savedTree.value : undefined,
    }),
    refusedItems.value,
  ),
  available: fitting.hasSlots(componentTree.value, tab),
});

const systemTabs = computed(() =>
  COMPONENT_TABS.filter((tab) => SYSTEM_TAB_IDS.includes(tab.id)).map(
    componentTab,
  ),
);

const propulsionWeaponTabs = computed(() =>
  COMPONENT_TABS.filter((tab) => !SYSTEM_TAB_IDS.includes(tab.id)).map(
    componentTab,
  ),
);

// The ship's systems, then its modules, then what moves and arms it.
const tabs = computed(() => [
  ...systemTabs.value,
  { id: VehicleLoadoutTabsEnum.MODULES },
  ...propulsionWeaponTabs.value,
  { id: VehicleLoadoutTabsEnum.PAINT },
]);

const componentTabs = computed(() =>
  Object.fromEntries(
    [...systemTabs.value, ...propulsionWeaponTabs.value].map((tab) => [
      tab.id,
      tab,
    ]),
  ),
);

const componentHint = (tab: { available: boolean }) => {
  if (!flightReady.value) {
    return t("labels.vehicleLoadout.notFlightReady");
  }

  return tab.available ? undefined : t("labels.vehicleLoadout.noSlots");
};

const { data: paints, isLoading: paintsLoading } = useModelPaints(modelSlug, {
  query: { enabled: () => flightReady.value && !!model.value?.hasPaints },
});

const pickedPaint = computed(() =>
  paints.value?.find((paint) => paint.id === paintId.value),
);

const paintHint = computed(() => {
  if (!flightReady.value) return t("labels.vehicleLoadout.notFlightReady");

  return model.value?.hasPaints
    ? undefined
    : t("labels.vehicleLoadout.unavailable.paints");
});

// The ship as a backdrop rather than a picture beside the controls: the
// angled view, coloured where there is one.
const backdrop = computed(() => {
  const media = model.value?.media;
  const file =
    pickedPaint.value?.media.angledViewColored ||
    media?.angledViewColored ||
    media?.angledView ||
    media?.storeImage;

  return file ? file.largeUrl || file.url : undefined;
});

const modulesFor = (ids: string[]) =>
  modules.value.filter((mod) => ids.includes(mod.id));

const hullCargo = computed(() => model.value?.metrics.cargo || 0);

// A ship that is not flight ready has modules but no slots to fit them in, so
// the category would open on an empty panel.
const modulesHint = computed(() => {
  if (!flightReady.value) {
    return t("labels.vehicleLoadout.notFlightReady");
  }

  return model.value?.hasModules
    ? undefined
    : t("labels.vehicleLoadout.unavailable.modules");
});

// The tab on show, as FormTabs settles it: the one asked for while it can be
// opened, else the first that can.
const pickedTab = ref<string | undefined>(props.tab);

// Held until the slots are known, so the editor does not open on the paints for
// as long as the component tabs before them are still empty.
const paintAvailable = computed(
  () => !!model.value?.hasPaints && !hardpointsPending.value,
);

const tabEnabled = (id: string) => {
  if (!flightReady.value) return false;
  if (id === VehicleLoadoutTabsEnum.MODULES) return !!model.value?.hasModules;
  if (id === VehicleLoadoutTabsEnum.PAINT) return paintAvailable.value;

  return !!componentTabs.value[id]?.available;
};

const currentTab = computed(() =>
  pickedTab.value && tabEnabled(pickedTab.value)
    ? pickedTab.value
    : tabs.value.find((entry) => tabEnabled(entry.id))?.id,
);

const { data: modelHardpoints, isPending: hardpointsPending } =
  useModelHardpoints(
    modelSlug,
    { source: HardpointSourceEnum.GAME_FILES },
    { query: { enabled: flightReady } },
  );

const savedTree = computed(() =>
  fitting.resolve(
    hullSlots.value ?? [],
    {
      ...savedValues().fittedModules,
      ...savedValues().fittedComponents,
    },
    savedValues().craftedComponents,
  ),
);

const loadoutDiff = useLoadoutDiff(fitting);

// Each fitting measured once, and the saved one only when it changes, rather
// than both again for every card on every pick.
const measuredNow = computed(() =>
  loadoutDiff.measure({
    hullCargo: hullCargo.value,
    modules: modulesFor(fittedModuleIds.value),
    hardpoints: modelHardpoints.value ?? [],
    tree: componentTree.value,
    weaponPoolSize: model.value?.metrics.weaponPoolSize,
    weaponRegenModifier: model.value?.metrics.weaponRegenModifier,
  }),
);

const measuredSaved = computed(() =>
  loadoutDiff.measure({
    hullCargo: hullCargo.value,
    modules: modulesFor(Object.values(savedValues().fittedModules)),
    hardpoints: modelHardpoints.value ?? [],
    tree: savedTree.value,
    weaponPoolSize: model.value?.metrics.weaponPoolSize,
    weaponRegenModifier: model.value?.metrics.weaponRegenModifier,
  }),
);

const figures = computed(() =>
  loadoutDiff.diff(measuredSaved.value, measuredNow.value, COMPONENT_TABS),
);

// The ship as the game files deliver it: the modules it comes with, and the
// stock part in every other slot.
const measuredStock = computed(() =>
  loadoutDiff.measure({
    hullCargo: hullCargo.value,
    modules: stockModules(modules.value),
    hardpoints: modelHardpoints.value ?? [],
    tree: fitting.resolve(
      hullSlots.value ?? [],
      stockModuleValues(modules.value),
    ),
    weaponPoolSize: model.value?.metrics.weaponPoolSize,
    weaponRegenModifier: model.value?.metrics.weaponRegenModifier,
  }),
);

// What the fitting on screen changes against the stock ship, as the loadout's
// page and read view list it.
const changesFromStock = computed(
  () =>
    loadoutDiff.diff(measuredStock.value, measuredNow.value, COMPONENT_TABS)
      .changed,
);

// The open tab's figures, each with how far it moved from the saved loadout.
const tabMetrics = computed(() => {
  if (currentTab.value === VehicleLoadoutTabsEnum.MODULES) {
    return {
      title: t("labels.vehicleLoadout.tabs.modules"),
      metrics: figures.value.modules,
    };
  }

  const metrics = currentTab.value && figures.value.tabs[currentTab.value];
  if (!metrics) return undefined;

  const title = t(`labels.vehicleLoadout.tabs.${currentTab.value}`);

  // Until the ship's hardpoints are in, a card would show a tab's own figures
  // and then grow its tiles under them; it holds placeholders instead.
  if (hardpointsPending.value) return { title, metrics: [], loading: true };

  if (!modelHardpoints.value?.length) return undefined;

  return { title, metrics };
});

/**
 * Everything the changes moved against the saved loadout, on every tab: a
 * summary of all that was done, in the words the tiles use, so a swap is never
 * out of sight on the tab it was not made on.
 */
const changedFigures = computed(() => figures.value.changed);

const slots = computed(() => moduleSlots(modules.value));

const moduleSockets = useModuleSockets();

const socketGroups = computed(() =>
  loadoutProblems.markRefused(
    moduleSockets.groups(modules.value, fittedModules.value || {}, {
      fittedOnly: !props.editable,
      saved: props.editable ? savedValues().fittedModules : undefined,
      contents: fitting.moduleContents,
    }),
    refusedItems.value,
  ),
);

/**
 * The socket the picker fills. None until one is picked, so the editor opens on
 * the ship as fitted; picking the active socket again, or pressing outside the
 * picker, closes it.
 */
const activeSlot = ref<string>();

// Whether the active socket is a module slot or a component one, and for a
// component, the tab it was opened from.
const activeKind = ref<"module" | "component">("module");

const activeTab = ref<string>();

// Whether the open socket is being filled or its part crafted: the craft
// control on a socket opens the crafter in the picker's place.
const activeMode = ref<"pick" | "craft">("pick");

const pickerOpen = computed(() => props.editable && !!activeSlot.value);

const pickerOpenFor = (tabId: string) =>
  pickerOpen.value &&
  activeKind.value === "component" &&
  activeTab.value === tabId;

// A draft waits on Apply or Discard; saving past it would drop it unseen.
const crafterOpen = computed(
  () => pickerOpen.value && activeMode.value === "craft",
);

const crafterOpenFor = (tabId: string) =>
  pickerOpenFor(tabId) && activeMode.value === "craft";

const choosingFor = (tabId: string) =>
  pickerOpenFor(tabId) && activeMode.value === "pick";

const fitted = computed(() => fittedModules.value || {});

const formRoot = ref<HTMLElement>();

// The ship takes the right two thirds of the editor, at its full height; the
// holo's frame reaches further left, fading in under the controls.
const PREVIEW_SHARE = 2 / 3;

const previewTrack = ref<HTMLElement>();

const previewInsets = useHoloShareInsets(previewTrack, formRoot, PREVIEW_SHARE);

const picker = ref<{ focus: () => void }>();

// One picker or crafter shows at a time, in whichever tab is open.
const setPicker = (instance: unknown) => {
  if (instance) picker.value = instance as { focus: () => void };
};

const socketButton = (slot: string) =>
  formRoot.value?.querySelector<HTMLElement>(
    `[data-test="loadout-socket-${slot}"]`,
  );

const craftButton = (slot: string) =>
  formRoot.value?.querySelector<HTMLElement>(
    `[data-test="loadout-socket-craft-${slot}"]`,
  );

const socketIn = (
  slots: LoadoutSocketSlot[],
  id: string,
): LoadoutSocketSlot | undefined => {
  for (const slot of slots) {
    if (slot.id === id) return slot;
    const inside = socketIn(
      [...(slot.children ?? []), ...(slot.stack ?? [])],
      id,
    );
    if (inside) return inside;
  }

  return undefined;
};

// The slots a socket stands for: one, or every slot of a stacked row.
const membersOf = (tabId: string | undefined, slotId: string | undefined) => {
  const tab = tabId && componentTabs.value[tabId];
  const slot =
    tab && slotId
      ? socketIn(
          tab.groups.flatMap((group) => group.slots),
          slotId,
        )
      : undefined;

  return slot?.members ?? (slotId ? [slotId] : []);
};

const activeMembers = computed(() =>
  membersOf(activeTab.value, activeSlot.value),
);

// The component socket under the pointer, lit on the holo like the open one.
const pointedSocket = ref<{ tabId: string; slotId: string }>();

const onSocketsPointerOver = (event: PointerEvent, tabId: string) => {
  const socket = (event.target as Element | null)?.closest<HTMLElement>(
    "[data-loadout-socket]",
  );
  const slotId = socket?.dataset.loadoutSocket;

  // It fires for every element the pointer crosses inside a socket too; the
  // holo only changes when the socket does.
  if (
    pointedSocket.value?.slotId === slotId &&
    pointedSocket.value?.tabId === tabId
  ) {
    return;
  }

  pointedSocket.value = slotId ? { tabId, slotId } : undefined;
};

const pointedMembers = computed(() =>
  pointedSocket.value
    ? membersOf(pointedSocket.value.tabId, pointedSocket.value.slotId)
    : [],
);

const onSocketSelect = async (
  slot: string,
  kind: "module" | "component" = "module",
  tabId?: string,
) => {
  const opening =
    activeSlot.value !== slot ||
    activeKind.value !== kind ||
    activeMode.value !== "pick";

  activeSlot.value = opening ? slot : undefined;
  activeKind.value = kind;
  activeTab.value = tabId;
  activeMode.value = "pick";
  hovered.value = undefined;

  // On desktop the picker comes after every socket in the page's order, so
  // the keyboard is handed to it rather than left to tab its way there.
  if (opening) {
    await nextTick();
    picker.value?.focus();
  }
};

// The row a part on the holo stands for: its own slot's, else the nearest one
// above it the list opens, a turret's for a gun the game fixes to it.
const socketForPath = (path: string) => {
  const names = path.split("/");

  for (let depth = names.length; depth > 0; depth -= 1) {
    const slotId = names.slice(0, depth).join("/");

    for (const [tabId, tab] of Object.entries(componentTabs.value)) {
      if (!tab.available) continue;

      const socket = socketIn(
        tab.groups.flatMap((group) => group.slots),
        slotId,
      );
      if (socket && !socket.locked) return { tabId, slotId };
    }
  }

  return undefined;
};

// A module's hull on the holo stands for its slot on the modules tab.
const moduleSocketFor = (path: string) =>
  slots.value.includes(path)
    ? { tabId: VehicleLoadoutTabsEnum.MODULES as string, slotId: path }
    : undefined;

const onPreviewPoint = (path: string | undefined) => {
  pointedSocket.value = path
    ? (socketForPath(path) ?? moduleSocketFor(path))
    : undefined;
};

const onPreviewSelect = (path: string) => {
  const socket = socketForPath(path);
  if (socket) {
    pickedTab.value = socket.tabId;
    void onSocketSelect(socket.slotId, "component", socket.tabId);
    return;
  }

  const moduleSocket = moduleSocketFor(path);
  if (!moduleSocket || !props.editable) return;

  pickedTab.value = moduleSocket.tabId;
  void onSocketSelect(moduleSocket.slotId, "module");
};

const onCraft = async (slot: string, tabId: string) => {
  const opening = activeSlot.value !== slot || activeMode.value !== "craft";

  activeSlot.value = opening ? slot : undefined;
  activeKind.value = "component";
  activeTab.value = tabId;
  activeMode.value = "craft";
  hovered.value = undefined;

  if (opening) {
    await nextTick();
    picker.value?.focus();
  }
};

// A stacked row is open on its first slot, which stands for the rest.
const activeComponentSlot = computed(() =>
  activeKind.value === "component" && activeSlot.value
    ? fitting.find(
        componentTree.value,
        activeMembers.value[0] ?? activeSlot.value,
      )
    : undefined,
);

// The ports above the active slot, whose tags a part in it may demand.
const ancestorIds = computed(() => {
  const path = activeComponentSlot.value?.path;
  if (!path) return [];

  const names = path.split("/");
  return names
    .slice(1)
    .map((_, depth) =>
      fitting.find(componentTree.value, names.slice(0, depth + 1).join("/")),
    )
    .map((above) => above?.slot.hardpointId)
    .filter((id): id is string => !!id);
});

const {
  data: componentOptions,
  isPending: componentOptionsPending,
  isPlaceholderData: componentOptionsStale,
} = useHardpointLoadoutOptions(
  () => activeComponentSlot.value?.slot.hardpointId ?? "",
  // What the slot came with, the ship it is on and the ports above it, which a
  // port inside a part cannot tell the server.
  () => ({
    stockId: activeComponentSlot.value?.slot.stock?.id,
    modelSlug: model.value?.slug,
    ancestorIds: ancestorIds.value,
  }),
  {
    query: {
      enabled: () => !!activeComponentSlot.value && activeMode.value === "pick",
    },
  },
);

const sessionStore = useSessionStore();

const { data: ownedComponents } = useHangarOwnedComponents({
  query: {
    enabled: () => props.editable && sessionStore.isAuthenticated,
  },
});

const componentCandidates = computed(() =>
  loadoutCandidates(
    componentOptions.value ?? [],
    ownedComponents.value ?? [],
    craftingKey,
  ),
);

// The crafted batches on offer show their crafted figures before one is picked.
useCraftedRecipes(fitting, () =>
  componentCandidates.value.flatMap(({ crafted }) => crafted ?? []),
);

// What the open slot holds: the batch crafted alike, else the part itself.
const selectedCandidateId = computed(() => {
  const entry = activeComponentSlot.value;
  const key = craftingKey(entry?.crafted);

  return (
    componentCandidates.value.find(
      ({ component, crafted }) =>
        !!crafted &&
        component.id === entry?.content?.id &&
        craftingKey(crafted) === key,
    )?.id ?? entry?.content?.id
  );
});

const pickerOptions = computed(() => {
  if (activeComponentSlot.value) {
    return fitting.options(
      componentCandidates.value,
      activeComponentSlot.value.slot,
      activeComponentSlot.value.content,
      selectedCandidateId.value,
    );
  }

  return activeSlot.value
    ? moduleSockets.options(
        modules.value,
        activeSlot.value,
        fitted.value[activeSlot.value],
        target.ownedModuleIds.value,
      )
    : [];
});

const pickerSorts = computed(() =>
  activeComponentSlot.value
    ? fitting.sorts(
        componentOptions.value ?? [],
        activeComponentSlot.value.slot,
      )
    : moduleSockets.sorts(pickerOptions.value),
);

// The phone and the desktop place the picker apart; both take these.
const pickerBindings = computed(() => {
  const component = activeComponentSlot.value;

  if (component) {
    return {
      title: slotName(component.slot.name),
      options: pickerOptions.value,
      selectedId: selectedCandidateId.value,
      sorts: pickerSorts.value,
      clearable: true,
      // The previous slot's list stays in the query until this one's lands.
      loading: componentOptionsPending.value || componentOptionsStale.value,
      facets: fitting.facets(),
    };
  }

  return {
    title: moduleSockets.slotLabel(activeSlot.value || ""),
    options: pickerOptions.value,
    selectedId: activeSlot.value ? fitted.value[activeSlot.value] : undefined,
    sorts: pickerSorts.value,
    clearable: true,
    loading: false,
    facets: [],
  };
});

/**
 * Pointing at an option previews it in the comparison for as long as the
 * pointer or focus stays on the list, then it returns to what is fitted, so
 * passing over options on the way to one never leaves it on another.
 */
const hovered = ref<{ slot: string; moduleId: string | null }>();

const onPreview = (moduleId: string | null) => {
  if (!activeSlot.value) return;

  hovered.value = { slot: activeSlot.value, moduleId };
};

const onPreviewEnd = () => {
  hovered.value = undefined;
};

const onPick = (itemId: string | null) => {
  const slot = activeSlot.value;
  if (!slot) return;

  const component = activeComponentSlot.value;
  if (component) {
    // What the slot already holds: nothing changes, its crafting included.
    if ((itemId ?? undefined) === selectedCandidateId.value) {
      void closePicker();
      return;
    }

    const candidate = componentCandidates.value.find(({ id }) => id === itemId);
    const partId = candidate?.component.id;
    const option = componentOptions.value?.find(
      (entry) => entry.component.id === partId,
    );

    // Another part is not the crafted one, and what sat inside the old part
    // went with it.
    const swapped = activeMembers.value.filter(
      (path) => partId !== fitting.find(componentTree.value, path)?.content?.id,
    );
    if (swapped.length) {
      craftedComponents.value = withoutCrafting(swapped);
    }

    // A stacked row stands for every identical slot: the pick fills them all.
    fittedComponents.value = activeMembers.value.reduce((next, path) => {
      const entry = fitting.find(componentTree.value, path);
      if (!entry) return next;
      if (option) fitting.learnOption(path, option);

      return fitting.pick(next, entry, partId ?? null);
    }, fittedComponents.value || {});

    onCrafted(candidate?.crafted);

    void closePicker();
    return;
  }

  // The module the slot already holds: nothing changes, and what sits in it
  // stays.
  if ((itemId ?? undefined) === fitted.value[slot]) {
    void closePicker();
    return;
  }

  const swap = () => {
    const next = { ...fitted.value };
    if (itemId) {
      next[slot] = itemId;
    } else {
      delete next[slot];
    }
    fittedModules.value = next;

    // What sat inside the module went with it.
    fittedComponents.value = Object.fromEntries(
      Object.entries(fittedComponents.value || {}).filter(
        ([path]) => !path.startsWith(`${slot}/`),
      ),
    );
    craftedComponents.value = withoutCrafting([slot]);

    // The pick is the answer the picker was opened for.
    void closePicker();
  };

  // Parts fitted inside the module go with it and are not brought back by
  // picking it again, so taking them out is asked first.
  const inside = Object.entries(fittedComponents.value || {}).filter(
    ([path, id]) => path.startsWith(`${slot}/`) && id !== EMPTIED,
  ).length;
  if (!inside) {
    swap();
    return;
  }

  displayConfirm({
    text: t("messages.confirm.vehicleLoadout.moduleContents", {
      count: inside,
    }),
    confirmText: itemId
      ? t("actions.vehicleLoadout.swapModule")
      : t("actions.vehicleLoadout.removeModule"),
    tone: AppConfirmTonesEnum.WARNING,
    onConfirm: swap,
  });
};

// The crafting of these slots and of everything inside them dropped.
const withoutCrafting = (paths: string[]) =>
  Object.fromEntries(
    Object.entries(craftedComponents.value || {}).filter(
      ([path]) =>
        !paths.some((gone) => path === gone || path.startsWith(`${gone}/`)),
    ),
  );

// The crafter's socket: its part as catalogued, and how it is crafted now. A
// stacked row is crafted as one: an applied crafting reaches every slot it
// stands for.
const activeCrafting = computed(() => {
  const entry = activeComponentSlot.value;
  if (activeMode.value !== "craft" || !entry?.content) return undefined;

  return {
    title: slotName(entry.slot.name),
    item: fitting.components.value[entry.content.id] ?? entry.content,
    crafted: entry.crafted,
  };
});

const crafterListeners = {
  apply: (crafted: CraftedPart) => {
    onCrafted(crafted);
    void closePicker();
  },
  remove: () => {
    onCrafted(undefined);
    void closePicker();
  },
  close: () => {
    void closePicker();
  },
};

const onCrafted = (crafted: CraftedPart | undefined) => {
  const next = { ...(craftedComponents.value || {}) };
  activeMembers.value.forEach((path) => {
    if (crafted) {
      next[path] = crafted;
    } else {
      delete next[path];
    }
  });
  craftedComponents.value = next;
};

// Focus inside the picker goes back to the socket it was filling, or it would
// fall to the page's start with the picker gone. A press outside has already
// put it where it went.
const closePicker = async () => {
  const slot = activeSlot.value;
  const hadFocus =
    !!slot &&
    !!formRoot.value
      ?.querySelector(".loadout-picker, .blueprint-crafter")
      ?.contains(document.activeElement);

  const crafting = activeMode.value === "craft";

  activeSlot.value = undefined;
  hovered.value = undefined;

  // The crafter goes back to the control that opened it: a socket the ship
  // locks takes no focus of its own.
  if (hadFocus) {
    await nextTick();
    (crafting ? craftButton(slot) : socketButton(slot))?.focus();
  }
};

const pickerListeners = {
  pick: onPick,
  preview: onPreview,
  previewEnd: onPreviewEnd,
  close: closePicker,
};

const hoveredComponent = (candidateId: string) => {
  const candidate = componentCandidates.value.find(
    ({ id }) => id === candidateId,
  );

  return candidate
    ? fitting.craft(candidate.component, candidate.crafted)
    : activeComponentSlot.value?.content;
};

// Against what the slot holds now, picked but not yet saved included, as the
// module comparison reads it.
const componentComparison = computed(() => {
  const entry = activeComponentSlot.value;
  if (!entry) return undefined;

  const hoveredId =
    hovered.value?.slot === activeSlot.value
      ? hovered.value?.moduleId
      : undefined;
  const to =
    hoveredId === undefined
      ? entry.content
      : hoveredId
        ? hoveredComponent(hoveredId)
        : undefined;

  return {
    from: entry.content,
    to,
    rows: fitting.compare(entry.content, to, entry.slot.category),
  };
});

const comparison = computed(() => {
  const slot = activeSlot.value;
  if (!slot || activeKind.value !== "module") {
    return undefined;
  }

  // Against what the socket holds now, picked but not yet saved included:
  // the swap the pointer is weighing is from that, not from the last save.
  const fittedId = fitted.value[slot];
  const moduleId =
    hovered.value?.slot === slot ? hovered.value.moduleId : fittedId;
  const others = Object.entries(fitted.value)
    .filter(([path]) => path !== slot)
    .map(([, id]) => id);

  return {
    from: modules.value.find((mod) => mod.id === fittedId),
    to: modules.value.find((mod) => mod.id === moduleId),
    others: modulesFor(others),
  };
});

const comlink = useComlink();

const { displayAlert, displayConfirm, displaySuccess } = useAppNotifications();

// The list the loadouts tab shows, set from the answer at once rather than
// left to the refetch the invalidation starts.
const updateCachedLoadouts = target.updateCachedLoadouts;

// One write at a time, the switch held while it runs, so an earlier answer can
// never land over a later choice; "saved" shows only once the server agrees.
const savingSwitch = ref(false);

const publicSaved = ref<InstanceType<typeof SavedIndicator>>();

const listedSaved = ref<InstanceType<typeof SavedIndicator>>();

const saveSwitch = async (
  key: "public" | "listed",
  value: boolean,
  saved?: InstanceType<typeof SavedIndicator>,
) => {
  const field = key === "public" ? "loadoutPublic" : "loadoutListed";
  const loadout = editedLoadout.value;
  if (!loadout) {
    setFieldValue(field, value);
    return;
  }
  if (savingSwitch.value) return;

  savingSwitch.value = true;

  try {
    await target.update(loadout.id, { [key]: value });
    resetField(field, { value });
    updateCachedLoadouts((entry) =>
      entry.id === loadout.id ? { ...entry, [key]: value } : entry,
    );
    saved?.show();
    await target.invalidate();
  } catch (error) {
    resetField(field, { value: !value });
    displayAlert({
      text: [t("messages.vehicleLoadout.failure"), firstErrorMessageFrom(error)]
        .filter(Boolean)
        .join(": "),
    });
  } finally {
    savingSwitch.value = false;
  }
};

const onTogglePublic = (value: boolean) =>
  saveSwitch("public", value, publicSaved.value);

const onToggleListed = (value: boolean) =>
  saveSwitch("listed", value, listedSaved.value);

// Switched on as asked, apart from the fitting, like the visibility: the
// active loadout is the one the ship's figures and plaque show. There is no
// switching it off; another loadout is switched on instead.
const activating = ref(false);

const activeSaved = ref<InstanceType<typeof SavedIndicator>>();

const onToggleActive = async (value: boolean) => {
  const loadout = editedLoadout.value;
  if (!loadout || !value || activating.value) return;

  activating.value = true;

  try {
    await target.activate(loadout.id);
    resetField("loadoutActive", { value: true });
    updateCachedLoadouts((entry) => ({
      ...entry,
      active: entry.id === loadout.id,
    }));
    activeSaved.value?.show();
    await target.invalidate({ hangar: true });
  } catch (error) {
    resetField("loadoutActive", { value: false });
    displayAlert({
      text: [t("messages.vehicleLoadout.failure"), firstErrorMessageFrom(error)]
        .filter(Boolean)
        .join(": "),
    });
  } finally {
    activating.value = false;
  }
};

/**
 * The parts the tree still reaches, and those inside a fitted module, which
 * this editor does not list yet and keeps as they are while the module stays.
 */
const fittedComponentsToSave = (values: LoadoutValues) => {
  const components = values.fittedComponents || {};
  const moduleSlots = Object.keys(values.fittedModules);
  const insideModule = Object.fromEntries(
    Object.entries(components).filter(([path]) =>
      moduleSlots.some((slot) => path.startsWith(`${slot}/`)),
    ),
  );

  // A crafted part the slot came with is saved as an item of its own.
  const craftedStock = Object.fromEntries(
    Object.keys(values.craftedComponents || {}).flatMap((path) => {
      const id = fitting.find(componentTree.value, path)?.content?.id;
      return id && !(path in components) ? [[path, id]] : [];
    }),
  );

  return {
    ...fitting.reachable(componentTree.value, components),
    ...insideModule,
    ...craftedStock,
  };
};

/**
 * How each crafted part the tree still holds was crafted, as the API takes
 * it. A crafted stock part is saved as an item of its own, holding the part
 * the slot came with, since a slot left alone carries no item to craft.
 */
const craftingToSave = (values: LoadoutValues) =>
  Object.fromEntries(
    Object.entries(values.craftedComponents || {}).flatMap(
      ([path, crafted]): [string, VehicleLoadoutItemCraftedInput][] =>
        fitting.find(componentTree.value, path)?.content
          ? [
              [
                path,
                {
                  blueprintId: crafted.blueprintId,
                  qualities: Object.entries(crafted.qualities).map(
                    ([position, quality]) => ({
                      position: Number(position),
                      quality,
                    }),
                  ),
                },
              ],
            ]
          : [],
    ),
  );

const saving = ref(false);

// A saved loadout needs a change to save, or an item the build refuses to take
// out; a new one saves the ship as it is.
const savable = computed(
  () => !editedLoadout.value || changed.value || !!refusedItems.value.length,
);

// Created by a save whose activation then failed: the retry finishes that one
// rather than creating another beside it.
const createdLoadout = ref<VehicleLoadout>();

// A loadout that links a build: its name and address, and for a new one the
// switches as picked. It has no fitting to write.
const saveLink = async (values: LoadoutValues) => {
  saving.value = true;

  const name = values.loadoutName.trim();
  const url = values.linkUrl.trim();

  try {
    // A retry after a failed switch-on finishes the loadout it created.
    const saved = editedLoadout.value ?? createdLoadout.value;

    if (saved) {
      await target.update(saved.id, {
        name,
        url,
        ...(editedLoadout.value ? {} : { public: values.loadoutPublic }),
      });
    } else {
      createdLoadout.value = await target.create({
        kind: VehicleLoadoutKindEnum.LINK,
        name,
        url,
        public: values.loadoutPublic,
      });
    }

    if (createdLoadout.value && values.loadoutActive) {
      await target.activate(createdLoadout.value.id);
    }

    await target.invalidate({ hangar: true });

    comlink.emit("close-modal");
  } catch (error) {
    displayAlert({
      text: [t("messages.vehicleLoadout.failure"), firstErrorMessageFrom(error)]
        .filter(Boolean)
        .join(": "),
    });
  } finally {
    saving.value = false;
  }
};

/**
 * Writes the loadout being edited, or a new one -- also on request beside the
 * one opened, which then stays as it was saved. A new loadout is switched on
 * as its Active switch says; a copy only when nothing else is, since replacing
 * an active build stays a choice of its own.
 */
const save = async (values: LoadoutValues, asNew: boolean) => {
  if (
    !props.editable ||
    !target.canSave.value ||
    !flightReady.value ||
    loadoutPending.value ||
    !(asNew ? changed.value : savable.value) ||
    crafterOpen.value
  ) {
    return;
  }

  if (!asNew && linking.value) {
    if (!linkMissing.value) await saveLink(values);
    return;
  }

  const crafting = craftingToSave(values);

  const asItems = (
    fitted: Record<string, string>,
    itemType: VehicleLoadoutItemTypeEnum,
  ): VehicleLoadoutItemInput[] =>
    Object.entries(fitted).map(([slotPath, itemId]) => ({
      slotPath,
      itemType,
      itemId,
      ...(itemType === VehicleLoadoutItemTypeEnum.COMPONENT &&
      crafting[slotPath]
        ? { crafted: crafting[slotPath] }
        : {}),
    }));

  const components = fittedComponentsToSave(values);

  const refusedPaths = new Set(
    refusedItems.value.map((problem) => problem.slotPath),
  );

  const items = [
    ...asItems(values.fittedModules, VehicleLoadoutItemTypeEnum.MODEL_MODULE),
    ...asItems(
      Object.fromEntries(
        Object.entries(components).filter(([, id]) => id !== EMPTIED),
      ),
      VehicleLoadoutItemTypeEnum.COMPONENT,
    ),
    ...Object.entries(components)
      .filter(([, id]) => id === EMPTIED)
      .map(([slotPath]) => ({
        slotPath,
        itemType: VehicleLoadoutItemTypeEnum.EMPTY,
      })),
  ].filter((item) => !refusedPaths.has(item.slotPath));
  const modelPaintId = values.paintId || null;
  // A cleared name goes back to the default the server gives, and so does the
  // opened loadout's own name on a copy of it, which would clash.
  const typed = values.loadoutName.trim();
  const name = asNew && typed === editedLoadout.value?.name ? "" : typed;
  const saved = asNew
    ? createdLoadout.value
    : (createdLoadout.value ?? editedLoadout.value);

  saving.value = true;

  try {
    if (saved) {
      await target.update(saved.id, {
        name,
        items,
        modelPaintId,
      });
    } else {
      createdLoadout.value = await target.create({
        kind: VehicleLoadoutKindEnum.FLEETYARDS,
        name,
        // A copy takes the server's default, not the switches of the loadout
        // it was copied from.
        ...(asNew
          ? {}
          : { public: values.loadoutPublic, listed: values.loadoutListed }),
        ...(listedSource.value?.powerPresets.length
          ? { powerPresets: listedSource.value.powerPresets }
          : {}),
        items,
        modelPaintId,
      });
    }

    const activate = asNew
      ? !target.activeLoadout.value
      : !editedLoadout.value && values.loadoutActive;

    if (createdLoadout.value && activate) {
      await target.activate(createdLoadout.value.id);
    }

    await target.invalidate({ hangar: true });

    if (!target.onShip.value) {
      displaySuccess({
        text: t("messages.vehicleLoadout.savedForModel", {
          model: model.value?.name,
        }),
      });
    }

    comlink.emit("close-modal", true);
  } catch (error) {
    // The reason -- a name another loadout already has, say -- is what tells
    // the owner what to change.
    displayAlert({
      text: [t("messages.vehicleLoadout.failure"), firstErrorMessageFrom(error)]
        .filter(Boolean)
        .join(": "),
    });
  } finally {
    saving.value = false;
  }
};

const onSubmit = handleSubmit((values) => save(values, false));

const onShip = target.onShip;

const canSave = target.canSave;

const title = computed(() =>
  props.vehicle
    ? t("headlines.vehicleLoadout", {
        vehicle: props.vehicle.name || props.vehicle.model?.name,
      })
    : t("headlines.modelLoadout", { model: model.value?.name }),
);

const router = useRouter();
const route = useRoute();
const loadoutDraftStore = useLoadoutDraftStore();
const redirectBackStore = useRedirectBackStore();

// Signing in leaves the page, so the fitting is kept and the ship's page opens
// it again once the reader is back and signed in, ready to save.
const signInToSave = () => {
  if (!model.value) return;

  loadoutDraftStore.keep(model.value.slug, {
    name: loadoutName.value,
    fittedModules: { ...(fittedModules.value ?? {}) },
    fittedComponents: { ...(fittedComponents.value ?? {}) },
    craftedComponents: { ...(craftedComponents.value ?? {}) },
    paintId: paintId.value,
    known: fitting.knowledge({
      ...(fittedModules.value ?? {}),
      ...(fittedComponents.value ?? {}),
    }),
  });
  redirectBackStore.setBackRoute({
    path: route.path,
    query: route.query,
  });
  comlink.emit("close-modal");
  void router.push({ name: "login" });
};

const onSaveAsNew = handleSubmit((values) => save(values, true));
</script>

<template>
  <Modal v-if="model" tabbed :title="title">
    <form
      :id="target.formId.value"
      ref="formRoot"
      class="vehicle-loadout"
      :class="{
        'vehicle-loadout--holo': previewShown,
        'vehicle-loadout--render': renderShown,
        'vehicle-loadout--see-through': seeThrough,
      }"
      :style="backdrop ? { '--loadout-backdrop': `url(${backdrop})` } : {}"
      data-test="vehicle-loadout-form"
      @submit.prevent="onSubmit"
    >
      <Loader
        :loading="initialising"
        relative
        immediate
        data-test="vehicle-loadout-loading"
      />

      <div
        v-if="flightReady && !initialising"
        v-show="!linking"
        ref="previewTrack"
        class="vehicle-loadout__preview"
      >
        <div class="vehicle-loadout__preview-frame">
          <LoadoutPreview
            :model-slug="modelSlug"
            :slots="previewSlots"
            :zoomable="inspecting"
            interactive
            :pickable="editable"
            :insets="previewInsets"
            :painted="currentTab === VehicleLoadoutTabsEnum.PAINT"
            :paint-id="paintId"
            :own-paint-ids="vehicle?.modelPaintIds"
            variant="backdrop"
            test-id="vehicle-loadout-preview"
            @available="previewShown = $event"
            @absent="previewAbsent = $event"
            @select="onPreviewSelect"
            @point="onPreviewPoint"
            :servicing-areas="servicingAreasShown"
            :highlighted-area="pointedArea"
            :cargo-grids="cargoGridsShown"
            :doors-open="doorsOpen"
            @servicing-areas="servicingAreas = $event"
            @overlays="overlays = $event"
          >
            <template #actions>
              <Btn
                v-if="servicingAreas.length"
                :aria-label="servicingAreasToggleLabel"
                v-tooltip="servicingAreasToggleLabel"
                :aria-pressed="servicingAreasShown"
                :active="servicingAreasShown"
                data-test="vehicle-loadout-servicing-areas-toggle"
                @click="servicingAreasShown = !servicingAreasShown"
              >
                <i class="fa-light fa-screwdriver-wrench" />
              </Btn>
              <Btn
                v-if="overlays.cargoGrids"
                :aria-label="cargoGridsToggleLabel"
                v-tooltip="cargoGridsToggleLabel"
                :aria-pressed="cargoGridsShown"
                :active="cargoGridsShown"
                data-test="vehicle-loadout-cargo-grids-toggle"
                @click="cargoGridsShown = !cargoGridsShown"
              >
                <i class="fa-light fa-boxes-stacked" />
              </Btn>
              <Btn
                v-if="overlays.doors"
                :aria-label="doorsToggleLabel"
                v-tooltip="doorsToggleLabel"
                :aria-pressed="doorsOpen"
                :active="doorsOpen"
                data-test="vehicle-loadout-doors-toggle"
                @click="doorsOpen = !doorsOpen"
              >
                <i class="fa-light fa-arrows-left-right" />
                <BetaBadge
                  :feature="FeatureFlagName.HOLO_DOOR_ANIMATION"
                  in-control
                  compact
                />
              </Btn>
            </template>
          </LoadoutPreview>
        </div>
      </div>

      <aside
        v-show="!linking"
        class="vehicle-loadout__ship"
        data-test="vehicle-loadout-ship"
      >
        <div class="vehicle-loadout__ship-header">
          <p class="vehicle-loadout__model">
            <!-- eslint-disable-next-line vue/no-v-html -->
            <span v-html="model.manufacturer?.name" />
            <strong>{{ model.name }}</strong>
          </p>
          <Btn
            variant="bare"
            :aria-label="figuresToggleLabel"
            v-tooltip="figuresToggleLabel"
            :aria-expanded="!inspecting"
            data-test="vehicle-loadout-inspect"
            @click="inspecting = !inspecting"
          >
            <i
              :class="
                inspecting ? 'fa-solid fa-caret-down' : 'fa-solid fa-caret-up'
              "
            />
          </Btn>
        </div>

        <Collapsed
          :visible="!inspecting"
          class="vehicle-loadout__figures-collapse"
        >
          <div class="vehicle-loadout__figures-list">
            <Transition name="fade-quick" mode="out-in" appear>
              <LoadoutMetrics
                v-if="tabMetrics"
                :key="tabMetrics.loading ? 'loading' : 'loaded'"
                v-bind="tabMetrics"
                class="vehicle-loadout__card"
              />
            </Transition>

            <LoadoutServicingAreas
              v-if="previewShown && servicingAreasShown"
              :title="t('labels.vehicleLoadout.servicingAreas')"
              :areas="servicingAreas"
              test-id="vehicle-loadout-servicing-areas"
              @point="pointedArea = $event"
            />

            <LoadoutChanges
              v-if="changedFigures.length"
              :title="t('labels.loadoutPicker.changed')"
              :figures="changedFigures"
              test-id="vehicle-loadout-changes"
            />

            <LoadoutChanges
              v-if="changesFromStock.length"
              :title="t('labels.vehicleLoadout.againstStock')"
              :figures="changesFromStock"
              test-id="vehicle-loadout-changes-from-stock"
            />
          </div>
        </Collapsed>
      </aside>

      <div class="vehicle-loadout__panel">
        <div
          v-if="editable && flightReady && linking"
          class="vehicle-loadout__link"
          data-test="vehicle-loadout-link"
          @keydown.enter.prevent
        >
          <FormInput
            name="linkUrl"
            :label="t('labels.vehicleLoadout.linkBuild')"
            :placeholder="t('labels.loadout.urlPlaceholder')"
            class="vehicle-loadout__link-url"
            data-test="vehicle-loadout-link-url"
          />
          <div v-if="erkulUrl || spviewerUrl" class="vehicle-loadout__planners">
            <Btn
              v-if="erkulUrl"
              :href="erkulUrl"
              :size="BtnSizesEnum.SM"
              class="erkul-link"
            >
              <i />
              {{ t("labels.hardpoints.erkul") }}
            </Btn>
            <Btn
              v-if="spviewerUrl"
              :href="spviewerUrl"
              :size="BtnSizesEnum.SM"
              class="spviewer-link"
            >
              <i />
              {{ t("labels.hardpoints.spviewer") }}
            </Btn>
          </div>
        </div>

        <p
          v-if="!flightReady"
          class="vehicle-loadout__hint"
          data-test="vehicle-loadout-not-flight-ready"
        >
          {{ t("labels.vehicleLoadout.notFlightReady") }}
        </p>

        <Alert
          v-if="refusedItems.length"
          class="vehicle-loadout__refused-alert"
          :variant="AlertVariantsEnum.WARNING"
          :size="AlertSizesEnum.COMPACT"
          :title="t('labels.vehicleLoadout.refused.title')"
          data-test="vehicle-loadout-refused"
        >
          <p>{{ t("labels.vehicleLoadout.refused.removedOnSave") }}</p>
          <ul class="vehicle-loadout__refused">
            <li v-for="problem in refusedItems" :key="problem.slotPath">
              {{ loadoutProblems.describe(problem) }}
            </li>
          </ul>
        </Alert>

        <Alert
          v-if="leftOutParts.length"
          class="vehicle-loadout__refused-alert"
          :variant="AlertVariantsEnum.INFO"
          :size="AlertSizesEnum.COMPACT"
          :title="
            listedSource
              ? t('labels.vehicleLoadout.refused.title')
              : t('labels.vehicleLoadout.gameOnly.title')
          "
          data-test="vehicle-loadout-game-only"
        >
          <p>{{ t("labels.vehicleLoadout.gameOnly.kept") }}</p>
          <ul class="vehicle-loadout__refused">
            <li v-for="part in leftOutParts" :key="part.slotPath">
              {{ loadoutProblems.place(part) }}
            </li>
          </ul>
        </Alert>

        <LoadoutContracts
          v-if="systemSource"
          :loadout="systemSource"
          class="vehicle-loadout__contracts"
        />

        <div v-if="listedSource" class="vehicle-loadout__owner">
          <strong>{{ listedSource.name }}</strong>
          {{ " " }}
          <LoadoutOwner :owner="listedSource.owner" />
        </div>

        <FormTabs
          v-show="!linking"
          :default-tab="tab"
          :active-tab="pickedTab"
          @update:active-tab="(id) => (pickedTab = id)"
          :sync-url="false"
          horizontal
          active-label-only
        >
          <template v-for="tab in tabs" :key="tab.id">
            <FormTab
              v-if="tab.id === VehicleLoadoutTabsEnum.MODULES"
              :id="VehicleLoadoutTabsEnum.MODULES"
              :label="t('labels.vehicleLoadout.tabs.modules')"
              :icon="categoryIcon('module')"
              :fields="['fittedModules']"
              :disabled="!flightReady || !model.hasModules"
              :hint="modulesHint"
            >
              <AsyncData
                :async-status="modulesAsyncStatus"
                :show-spinner="false"
              >
                <template #resolved>
                  <div
                    class="vehicle-loadout__category"
                    :class="{
                      'vehicle-loadout__category--picking':
                        pickerOpen && activeKind === 'module' && !mobile,
                    }"
                  >
                    <div
                      v-if="flightReady && slots.length"
                      class="vehicle-loadout__sockets"
                      data-test="vehicle-loadout-fitted"
                    >
                      <SocketBoard
                        :active="
                          activeKind === 'module' ? activeSlot : undefined
                        "
                        :groups="socketGroups"
                        :editable="editable"
                        @update:active="
                          (slot) => onSocketSelect(slot, 'module')
                        "
                      >
                        <template
                          v-if="pickerOpen && activeKind === 'module' && mobile"
                          #active
                        >
                          <Picker
                            :key="activeSlot"
                            :ref="setPicker"
                            v-bind="pickerBindings"
                            sheet
                            v-on="pickerListeners"
                          >
                            <template v-if="comparison" #comparison>
                              <Comparison
                                :hull-cargo="hullCargo"
                                :others="comparison.others"
                                :from="comparison.from"
                                :to="comparison.to"
                              />
                            </template>
                          </Picker>
                        </template>
                      </SocketBoard>
                    </div>

                    <Picker
                      v-if="pickerOpen && activeKind === 'module' && !mobile"
                      :key="activeSlot"
                      :ref="setPicker"
                      class="vehicle-loadout__picker"
                      v-bind="pickerBindings"
                      v-on="pickerListeners"
                    >
                      <template v-if="comparison" #comparison>
                        <Comparison
                          :hull-cargo="hullCargo"
                          :others="comparison.others"
                          :from="comparison.from"
                          :to="comparison.to"
                        />
                      </template>
                    </Picker>

                    <p
                      v-if="
                        !editable &&
                        flightReady &&
                        slots.length &&
                        !socketGroups.length
                      "
                      class="vehicle-loadout__hint"
                      data-test="vehicle-loadout-nothing-fitted"
                    >
                      {{ t("labels.vehicleLoadout.nothingFitted") }}
                    </p>

                    <div
                      v-if="flightReady && !slots.length"
                      class="vehicle-loadout__empty"
                      data-test="vehicle-loadout-no-slots"
                    >
                      <i class="fa-duotone fa-layer-minus" aria-hidden="true" />
                      <p>{{ t("labels.vehicleLoadout.noSlots") }}</p>
                    </div>
                  </div>
                </template>
              </AsyncData>
            </FormTab>
            <FormTab
              v-else-if="tab.id === VehicleLoadoutTabsEnum.PAINT"
              :id="VehicleLoadoutTabsEnum.PAINT"
              :label="t('labels.vehicle.modelPaintSelect.label')"
              icon="fa-duotone fa-paint-roller"
              :fields="['paintId']"
              :disabled="!flightReady || !paintAvailable"
              :hint="paintHint"
            >
              <PaintTab
                v-model="paintId"
                :paints="paints ?? []"
                :loading="paintsLoading"
                :editable="editable"
              />
            </FormTab>
            <FormTab
              v-else
              :id="tab.id"
              :label="componentTabs[tab.id].label"
              :icon="componentTabs[tab.id].icon"
              :fields="['fittedComponents']"
              :disabled="!flightReady || !componentTabs[tab.id].available"
              :hint="componentHint(componentTabs[tab.id])"
            >
              <AsyncData
                :async-status="hullSlotsAsyncStatus"
                :show-spinner="false"
              >
                <template #resolved>
                  <div
                    class="vehicle-loadout__category"
                    :class="{
                      'vehicle-loadout__category--picking':
                        pickerOpenFor(tab.id) && !mobile,
                    }"
                  >
                    <div
                      v-if="componentTabs[tab.id].groups.length"
                      class="vehicle-loadout__sockets"
                      :data-test="`vehicle-loadout-${tab.id}`"
                      @pointerover="onSocketsPointerOver($event, tab.id)"
                      @pointerleave="pointedSocket = undefined"
                    >
                      <SocketBoard
                        :active="
                          activeKind === 'component' && activeMode === 'pick'
                            ? activeSlot
                            : undefined
                        "
                        :crafting="
                          crafterOpenFor(tab.id) ? activeSlot : undefined
                        "
                        :groups="componentTabs[tab.id].groups"
                        :editable="editable"
                        @update:active="
                          (slot) => onSocketSelect(slot, 'component', tab.id)
                        "
                        @craft="(slot) => onCraft(slot, tab.id)"
                      >
                        <template
                          v-if="pickerOpenFor(tab.id) && mobile"
                          #active
                        >
                          <Crafter
                            v-if="activeCrafting"
                            :key="`craft-${activeSlot}`"
                            :ref="setPicker"
                            v-bind="activeCrafting"
                            sheet
                            v-on="crafterListeners"
                          />
                          <Picker
                            v-else-if="choosingFor(tab.id)"
                            :key="activeSlot"
                            :ref="setPicker"
                            v-bind="pickerBindings"
                            sheet
                            v-on="pickerListeners"
                          >
                            <template v-if="componentComparison" #comparison>
                              <ComponentComparison
                                v-bind="componentComparison"
                              />
                            </template>
                          </Picker>
                        </template>
                      </SocketBoard>
                    </div>

                    <Crafter
                      v-if="crafterOpenFor(tab.id) && !mobile && activeCrafting"
                      :key="`craft-${activeSlot}`"
                      :ref="setPicker"
                      class="vehicle-loadout__picker"
                      v-bind="activeCrafting"
                      v-on="crafterListeners"
                    />
                    <Picker
                      v-else-if="choosingFor(tab.id) && !mobile"
                      :key="activeSlot"
                      :ref="setPicker"
                      class="vehicle-loadout__picker"
                      v-bind="pickerBindings"
                      v-on="pickerListeners"
                    >
                      <template v-if="componentComparison" #comparison>
                        <ComponentComparison v-bind="componentComparison" />
                      </template>
                    </Picker>

                    <p
                      v-if="!componentTabs[tab.id].groups.length"
                      class="vehicle-loadout__hint"
                      :data-test="`vehicle-loadout-${tab.id}-nothing-fitted`"
                    >
                      {{ t("labels.vehicleLoadout.nothingFitted") }}
                    </p>
                  </div>
                </template>
              </AsyncData>
            </FormTab>
          </template>
        </FormTabs>
      </div>
    </form>

    <template v-if="editable && flightReady && canSave" #footer-start>
      <div
        class="vehicle-loadout__identity"
        data-test="vehicle-loadout-identity"
      >
        <FormInput
          name="loadoutName"
          :label="t('labels.vehicleLoadout.loadoutName')"
          :placeholder="t('labels.vehicleLoadout.loadoutName')"
          no-label
          inline
          class="vehicle-loadout__name"
          data-test="vehicle-loadout-name"
        />
        <FormToggle
          :model-value="loadoutPublic"
          name="loadoutPublic"
          :label="t('labels.loadout.public')"
          :disabled="savingSwitch"
          no-placeholder
          class="vehicle-loadout__switch"
          data-test="vehicle-loadout-public"
          @update:model-value="onTogglePublic"
        />
        <SavedIndicator v-if="editedLoadout" ref="publicSaved" />
        <!-- A build on another site has no fitting here to show. -->
        <FormToggle
          v-if="!linking"
          v-tooltip="t('labels.loadout.listedHint')"
          :model-value="loadoutListed"
          name="loadoutListed"
          :label="t('labels.loadout.listed')"
          :disabled="savingSwitch"
          no-placeholder
          class="vehicle-loadout__switch"
          data-test="vehicle-loadout-listed"
          @update:model-value="onToggleListed"
        />
        <SavedIndicator v-if="editedLoadout && !linking" ref="listedSaved" />
        <FormToggle
          v-if="onShip"
          :model-value="loadoutActive"
          name="loadoutActive"
          :label="t('labels.loadout.active')"
          :disabled="activating || (!!editedLoadout && editedLoadout.active)"
          no-placeholder
          class="vehicle-loadout__switch"
          data-test="vehicle-loadout-active"
          @update:model-value="onToggleActive"
        />
        <SavedIndicator v-if="onShip && editedLoadout" ref="activeSaved" />
      </div>
    </template>

    <template v-if="editable && !canSave" #footer>
      <CartAddLoadout :items="cartItems" in-modal />
      <Btn
        v-if="flightReady"
        data-test="vehicle-loadout-sign-in"
        @click="signInToSave"
      >
        <i class="fa-duotone fa-right-to-bracket" />
        {{ t("actions.vehicleLoadout.signInToSave") }}
      </Btn>
    </template>
    <template v-else-if="editable" #footer>
      <CartAddLoadout v-if="!linking" :items="cartItems" in-modal />
      <Btn
        v-if="flightReady && !editedLoadout && !createdLoadout && !basedOn"
        :variant="BtnVariantsEnum.GHOST"
        class="vehicle-loadout__mode"
        data-test="vehicle-loadout-mode"
        @click="linkMode = !linkMode"
      >
        <i
          :class="
            linkMode ? 'fa-duotone fa-screwdriver-wrench' : 'fa-duotone fa-link'
          "
        />
        {{
          linkMode
            ? t("actions.vehicleLoadout.createOnFleetyards")
            : t("actions.vehicleLoadout.linkInstead")
        }}
      </Btn>
      <Btn
        :type="BtnTypesEnum.SUBMIT"
        :form="target.formId.value"
        :loading="saving"
        :disabled="
          !flightReady ||
          loadoutPending ||
          !savable ||
          linkMissing ||
          crafterOpen
        "
        data-test="vehicle-loadout-save"
      >
        {{ t("actions.vehicleLoadout.saveLoadout") }}
      </Btn>
      <Btn
        v-if="editedLoadout && changed && !linking"
        :loading="saving"
        :disabled="!flightReady || loadoutPending || crafterOpen"
        data-test="vehicle-loadout-save-as-new"
        @click="onSaveAsNew"
      >
        {{ t("actions.vehicleLoadout.saveAsNewLoadout") }}
      </Btn>
    </template>
  </Modal>
</template>

<style lang="scss" scoped>
@import "index";
</style>
