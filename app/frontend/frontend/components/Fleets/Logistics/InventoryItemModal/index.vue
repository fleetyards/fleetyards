<script lang="ts">
export default {
  name: "FleetLogisticsInventoryItemModal",
};
</script>

<script lang="ts" setup>
import { useField, useForm } from "vee-validate";
import Modal from "@/shared/components/AppModal/Inner/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import {
  BtnTypesEnum,
  BtnVariantsEnum,
} from "@/shared/components/base/Btn/types";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import { InputTypesEnum } from "@/shared/components/base/FormInput/types";
import FormTextarea from "@/shared/components/base/FormTextarea/index.vue";
import FormFileInput from "@/shared/components/base/FormFileInput/index.vue";
import { AllowedFileTypes } from "@/shared/components/DirectUpload/types";
import BaseSelect from "@/shared/components/base/Select/index.vue";
import { BaseSelectVariantsEnum } from "@/shared/components/base/Select/types";
import { useI18n } from "@/shared/composables/useI18n";
import { useContractDepositOptions } from "@/frontend/composables/useContractDepositOptions";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { useComlink } from "@/shared/composables/useComlink";
import { useModalDirty } from "@/shared/components/AppModal/dirty";
import { useFormDirty } from "@/shared/composables/useFormDirty";
import ItemPicker from "@/frontend/components/Logistics/ItemPicker/index.vue";
import ItemPickerField from "@/frontend/components/Logistics/ItemPickerField/index.vue";
import BlueprintCrafter from "@/frontend/components/Blueprints/Crafter/index.vue";
import { type PickedItem } from "@/frontend/components/Logistics/types";
import { useCraftingStep } from "@/frontend/composables/useCraftingStep";
import {
  type StockLot,
  lotEntry,
  useStockLots,
} from "@/frontend/composables/useStockLots";
import {
  type Fleet,
  type FleetInventory,
  type FilterOption,
  type FleetMember,
  fleetMembers as fetchFleetMembers,
  fleetInventoryStock as fetchStock,
  useCreateFleetInventoryItem,
  InventoryCategoryEnum,
  InventoryUnitEnum,
} from "@/services/fyApi";
import { type BaseSelectParams } from "@/shared/components/base/Select/index.vue";
import { useInventoryOptions } from "@/frontend/composables/useInventoryOptions";
import { useItemPickerStep } from "@/frontend/composables/useItemPickerStep";
import { useSessionStore } from "@/frontend/stores/session";
import {
  UNASSIGNED,
  holderIdFor,
  holderValue,
  useStockHolders,
} from "@/frontend/composables/useStockHolders";

type StockItem = StockLot;

type Props = {
  fleet: Fleet;
  inventory: FleetInventory;
  initialEntryType?: "deposit" | "withdrawal";
};

const props = defineProps<Props>();

const { t, toQuantity } = useI18n();
const { displaySuccess, displayAlert } = useAppNotifications();
const comlink = useComlink();
const { unitOptionsFor, entryTypeOptions } = useInventoryOptions();
const sessionStore = useSessionStore();
const currentUser = computed(() => sessionStore.currentUser);
const { holderName } = useStockHolders();

const submitting = ref(false);
const entryType = ref<"deposit" | "withdrawal">(
  props.initialEntryType ?? "deposit",
);
const selectedStockItem = ref<string | undefined>(undefined);
const stockItems = ref<StockItem[]>([]);
// One slot for whichever catalogue the item came from, so the submit and the
// name-edit rule stay single rather than growing a branch per item type.
// Declared before `unitOptions`, which reads it.
const pickedItem = ref<PickedItem | undefined>(undefined);

// Picking an existing position copies its unit but drops the catalogue
// reference on purpose -- a new entry is not a reference to what the old ones
// pointed at. That reference is also what says `units` is on offer, so the
// position is remembered here instead: without it the options watcher drags a
// piece-counted position back to SCU and the entry lands on a different
// position than the one that was picked.
const selectedPosition = ref<StockItem | undefined>(undefined);

// The position's own unit is the evidence, not its item: the stock list does
// not carry the catalogue reference, and it does not need to. The API accepted
// the position as it stands, so whatever unit it is recorded in is a unit this
// commodity may be recorded in.
const countedSelection = computed(() =>
  pickedItem.value
    ? pickedItem.value.counted
    : selectedPosition.value?.unit === "units" || undefined,
);

const isDeposit = computed(() => entryType.value === "deposit");

// Goods put straight into a contract's destination count towards it only when
// the deposit names it.
const filableContracts = useContractDepositOptions(
  () => ({
    kind: "fleet",
    fleetSlug: props.fleet.slug,
    slug: props.inventory.slug,
  }),
  isDeposit,
);
const contractOptions = computed(() => [
  { value: "", label: t("labels.logistics.noContract") },
  ...filableContracts.value,
]);
const contractId = ref<string>("");

watch(filableContracts, (options) => {
  if (!options.some((option) => option.value === contractId.value)) {
    contractId.value = "";
  }
});

const modalTitle = computed(() => {
  if (picking.value) return pickTitle.value;
  if (step.value === "crafting") return t("headlines.logistics.crafting");

  return isDeposit.value
    ? t("headlines.logistics.deposit")
    : t("headlines.logistics.withdrawal");
});

const validationSchema = {
  name: "required|min:2",
  quantity: "required|min_value:0",
  quality: "required|between:0,1000",
};

// Left blank rather than defaulted, so the amount and grade of a deposit are
// entered for the goods at hand instead of slipping through as a 1 and a 0
// nobody chose.

const initialValues = {
  name: "",
  category: InventoryCategoryEnum.COMMODITY as InventoryCategoryEnum,
  quantity: undefined as number | undefined,
  unit: InventoryUnitEnum.SCU as InventoryUnitEnum,
  quality: undefined as number | undefined,
  memberId: undefined as string | undefined,
  // A deposit is carried by whoever records it until they say otherwise.
  holderId: (currentUser.value?.id ?? UNASSIGNED) as string | undefined,
  image: undefined as string | undefined,
  notes: "",
};

const { defineField, handleSubmit, setFieldValue, values } = useForm({
  initialValues,
});

// Named by the picker or by an existing position rather than typed, so the
// rule lives here instead of on an input. A withdrawal names its goods by the
// stock position it picks, so only a deposit asks.
const { value: name, errorMessage: nameError } = useField<string>(
  "name",
  computed(() => (isDeposit.value ? validationSchema.name : "")),
  { label: t("labels.logistics.itemPicker.field") },
);
const [category] = defineField("category");

const {
  step,
  showStep,
  picking,
  showPicker,
  pickTitle,
  graded,
  categoryLabel,
  pickerCategory,
  applySelection,
  clearItem,
} = useItemPickerStep({
  name,
  category,
  pickedItem,
  setFieldValue,
  onReset: () => {
    selectedExistingItem.value = undefined;
    selectedPosition.value = undefined;
  },
});

const {
  crafted,
  canApply: craftingCanApply,
  craftable,
  craftableType,
  craftedLabel,
  openCrafting,
  applyCrafting,
  removeCrafting,
  onCrafted,
  clearCrafted,
} = useCraftingStep({ pickedItem, isDeposit, showStep });

// The item, where it is filed, and how it was crafted, on one line.
const itemMeta = computed(() =>
  [categoryLabel.value, craftedLabel.value].filter(Boolean).join(" · "),
);

const [quantity, quantityProps] = defineField("quantity");
const [unit] = defineField("unit");
const [quality, qualityProps] = defineField("quality");
const [memberId] = defineField("memberId");
const [holderId] = defineField("holderId");
const [image, imageProps] = defineField("image");
const [notes, notesProps] = defineField("notes");

// A counted commodity is the only thing that puts `units` on offer under the
// commodity category, and only the picked item knows -- so the options follow
// the pick as well as the category.
const unitOptions = unitOptionsFor(category, countedSelection);

// The category dictates which units make sense, so a category change pulls the
// unit along instead of leaving an impossible pairing the API would reject.
watch(unitOptions, (options) => {
  if (options.some((option) => option.value === unit.value)) return;

  setFieldValue("unit", options[0].value as InventoryUnitEnum);
});

// Load stock items for withdrawal picker
const loadStockItems = async () => {
  try {
    const data = await fetchStock(props.fleet.slug, props.inventory.slug);
    stockItems.value = data as unknown as StockItem[];
  } catch {
    stockItems.value = [];
  }
};

const {
  lotOptions: stockItemOptions,
  positionOptions: existingItemOptions,
  lotAt,
} = useStockLots(stockItems);

// Load stock on mount for both withdrawal picker and deposit name suggestions
onMounted(() => {
  void loadStockItems();
});

const selectedExistingItem = ref<string | undefined>(undefined);

watch(selectedExistingItem, (val) => {
  if (!val) return;

  const picked = lotAt(val);
  if (!picked) return;

  selectedPosition.value = picked;
  setFieldValue("name", picked.name);
  /* eslint-disable @typescript-eslint/no-explicit-any */
  setFieldValue("category", picked.category as any);
  setFieldValue("unit", picked.unit as any);
  /* eslint-enable @typescript-eslint/no-explicit-any */
  pickedItem.value = undefined;
  crafted.value = undefined;
});

// When switching to withdrawal, load stock
watch(entryType, (val) => {
  if (val === "withdrawal") {
    void loadStockItems();
    setFieldValue("holderId", undefined);
  } else {
    setFieldValue("holderId", currentUser.value?.id ?? UNASSIGNED);
    holderTouched.value = false;
  }
  selectedStockItem.value = undefined;
  selectedPosition.value = undefined;
  pickedItem.value = undefined;
});

// A withdrawal comes out of one lot, and carries what that lot is.
watch(selectedStockItem, (val) => {
  const picked = lotAt(val);
  if (!picked) return;

  selectedPosition.value = picked;
  pickedItem.value = undefined;
  crafted.value = undefined;
  setFieldValue("name", picked.name);
  /* eslint-disable @typescript-eslint/no-explicit-any */
  setFieldValue("category", picked.category as any);
  setFieldValue("unit", picked.unit as any);
  /* eslint-enable @typescript-eslint/no-explicit-any */

  const entry = lotEntry(picked);

  pickedItem.value = entry.item;
  crafted.value = entry.crafted;
});

// A withdrawal comes out of the grade its stock row is held at -- 800, 0, or
// NULL for stock nobody graded -- exactly, since stock is grouped by it and a
// withdrawal at any other grade would leave the row it came from untouched.
const withdrawnQuality = computed(
  () => lotAt(selectedStockItem.value)?.quality ?? null,
);

// A withdrawal comes out of one holder's share of the lot, so what it may
// take is that share rather than the lot's total.
const selectedLotHolders = computed(
  () => lotAt(selectedStockItem.value)?.holders ?? [],
);

const withdrawalHolderOptions = computed<FilterOption[]>(() =>
  selectedLotHolders.value.map((share) => ({
    value: holderValue(share),
    label: `${holderName(share)} · ${toQuantity(share.netQuantity)} ${t(`labels.logistics.units.${unit.value}`)}`,
  })),
);

const selectedStockMax = computed(() => {
  const lot = lotAt(selectedStockItem.value);
  if (!lot) return undefined;
  if (!lot.holders) return lot.netQuantity;

  return lot.holders.find((share) => holderValue(share) === holderId.value)
    ?.netQuantity;
});

// Picking a lot hands the withdrawal to whoever carries most of it -- the
// first share, as the API sorts them.
watch(selectedStockItem, () => {
  if (isDeposit.value) return;

  setFieldValue(
    "holderId",
    selectedLotHolders.value[0]
      ? holderValue(selectedLotHolders.value[0])
      : undefined,
  );
});

// Members seen in either picker, so the holder select can label one the
// member select chose.
const knownMembers = new Map<string, string>();

const holderTouched = ref(false);

// The member a deposit is for carries it, unless someone picked a holder.
watch(memberId, (value) => {
  if (!isDeposit.value || holderTouched.value || !value) return;

  setFieldValue("holderId", value);
});

const fetchHolders = (params: BaseSelectParams<FilterOption>) => {
  return fetchFleetMembers(props.fleet.slug, {
    q: { usernameCont: params.search || undefined, stateIn: ["accepted"] },
  });
};

const formatHolders = (response: { items: FleetMember[] }) => {
  const members = (response.items || []).map((m) => {
    knownMembers.set(m.userId || "", m.username);

    return { label: m.username, value: m.userId || "" };
  });

  const pinned: FilterOption[] = [
    { label: t("labels.logistics.unassigned"), value: UNASSIGNED },
  ];

  if (currentUser.value?.id) {
    pinned.push({
      label: currentUser.value.username,
      value: currentUser.value.id,
    });
  }

  const chosen = holderId.value;

  if (chosen && !pinned.some((option) => option.value === chosen)) {
    const username = knownMembers.get(chosen);
    if (username) pinned.push({ label: username, value: chosen });
  }

  return [
    ...pinned,
    ...members.filter(
      (member) => !pinned.some((option) => option.value === member.value),
    ),
  ];
};

const fetchMembers = (params: BaseSelectParams<FilterOption>) => {
  return fetchFleetMembers(props.fleet.slug, {
    q: { usernameCont: params.search || undefined, stateIn: ["accepted"] },
  });
};

const formatMembers = (response: { items: FleetMember[] }) => {
  return (response.items || []).map((m) => {
    knownMembers.set(m.userId || "", m.username);

    return { label: m.username, value: m.userId || "" };
  });
};

const createMutation = useCreateFleetInventoryItem();

// Deposit or withdrawal and the position or item picked live outside the form.
const entryChoice = computed(() => ({
  entryType: entryType.value,
  selectedStockItem: selectedStockItem.value,
  selectedExistingItem: selectedExistingItem.value,
  pickedItemId: pickedItem.value?.id,
  crafted: crafted.value,
  contractId: contractId.value,
}));

const formDirty = useFormDirty(values, initialValues);
const choiceDirty = useFormDirty(entryChoice, { ...entryChoice.value });

useModalDirty(() => formDirty.value || choiceDirty.value);

const onSubmit = handleSubmit(async (values) => {
  submitting.value = true;

  await createMutation
    .mutateAsync({
      fleetSlug: props.fleet.slug,
      fleetInventorySlug: props.inventory.slug,
      data: {
        name: values.name,
        category: values.category,
        quantity:
          values.category === "commodity"
            ? Number(values.quantity)
            : Math.round(Number(values.quantity)),
        unit: values.unit,
        entryType: entryType.value,
        quality: isDeposit.value
          ? graded.value && values.quality != null
            ? Number(values.quality)
            : undefined
          : withdrawnQuality.value,
        memberId: values.memberId || undefined,
        holderId: holderIdFor(values.holderId),
        image: values.image || undefined,
        notes: values.notes || undefined,
        itemType: pickedItem.value?.type,
        itemId: pickedItem.value?.id,
        craftedBlueprintId: crafted.value?.blueprintId,
        craftedQualities: crafted.value?.qualities,
        contractId: (isDeposit.value && contractId.value) || undefined,
      },
    })
    .then(() => {
      displaySuccess({
        text: isDeposit.value
          ? t("messages.logistics.inventoryItem.deposit.success")
          : t("messages.logistics.inventoryItem.withdrawal.success"),
      });
      comlink.emit("fleet-inventory-item-created");
      comlink.emit("close-modal", true);
    })
    .catch(() => {
      displayAlert({
        text: isDeposit.value
          ? t("messages.logistics.inventoryItem.deposit.failure")
          : t("messages.logistics.inventoryItem.withdrawal.failure"),
      });
    })
    .finally(() => {
      submitting.value = false;
    });
});
</script>

<template>
  <Modal :title="modalTitle" :flush="picking">
    <ItemPicker
      v-if="picking"
      :category="pickerCategory"
      @select="applySelection"
    />

    <!-- The shared crafter, with this modal's footer driving it. -->
    <BlueprintCrafter
      v-if="step === 'crafting' && pickedItem"
      ref="itemCrafter"
      :title="pickedItem.name"
      :item="pickedItem"
      :craftable-type="craftableType"
      :crafted="crafted"
      embedded
      @apply="onCrafted"
      @remove="clearCrafted"
    />

    <!-- Hidden rather than unmounted while another step is open, so nothing
         typed into it is lost. -->
    <form
      v-show="step === 'form'"
      id="create-inventory-item-form"
      ref="itemPickerForm"
      @submit.prevent="onSubmit"
    >
      <BaseSelect
        v-model="entryType"
        :options="entryTypeOptions"
        :label="t('labels.logistics.entryType')"
        name="entryType"
        :searchable="false"
      />

      <BaseSelect
        v-model="memberId"
        :query-fn="fetchMembers"
        :query-response-formatter="formatMembers"
        :label="t('labels.logistics.member')"
        name="memberId"
        :searchable="true"
        :nullable="true"
      />

      <!-- Withdrawal: pick from existing stock -->
      <template v-if="!isDeposit">
        <BaseSelect
          v-model="selectedStockItem"
          :options="stockItemOptions"
          :label="t('labels.logistics.selectItem')"
          name="stockItem"
          :searchable="true"
        />

        <BaseSelect
          v-if="withdrawalHolderOptions.length"
          v-model="holderId"
          :options="withdrawalHolderOptions"
          :label="t('labels.logistics.holder')"
          name="holderId"
          :searchable="false"
          data-test="withdrawal-holder"
        />

        <p v-if="selectedStockMax !== undefined" class="text-muted">
          {{ t("labels.logistics.currentStock") }}:
          {{ toQuantity(selectedStockMax) }}
          {{ t(`labels.logistics.units.${unit}`) }}
        </p>
      </template>

      <!-- Deposit: pick existing or manual entry -->
      <template v-if="isDeposit">
        <BaseSelect
          v-if="existingItemOptions.length"
          v-model="selectedExistingItem"
          :options="existingItemOptions"
          :label="t('labels.logistics.existingItem')"
          name="existingItem"
          :searchable="true"
          :nullable="true"
        />
        <ItemPickerField
          name="catalogueItem"
          :value="name"
          :category-label="itemMeta"
          :craft-label="
            craftable ? t('labels.logistics.crafted.edit') : undefined
          "
          :crafted="!!crafted"
          :error="nameError"
          @open="showPicker(true)"
          @clear="clearItem"
          @craft="openCrafting"
        />

        <BaseSelect
          v-model="holderId"
          :query-fn="fetchHolders"
          :query-response-formatter="formatHolders"
          :label="t('labels.logistics.holder')"
          name="holderId"
          :searchable="true"
          data-test="deposit-holder"
          @update:model-value="holderTouched = true"
        />
      </template>

      <div class="row">
        <div class="col-6">
          <FormInput
            v-model="quantity"
            v-bind="quantityProps"
            name="quantity"
            :type="InputTypesEnum.NUMBER"
            :rules="validationSchema.quantity"
            :label="t('labels.logistics.quantity')"
            :min="0"
            :step="unit === InventoryUnitEnum.UNITS ? 1 : 0.001"
            no-placeholder
            :max="!isDeposit && selectedStockMax ? selectedStockMax : undefined"
          >
            <template #suffix>
              <template v-if="isDeposit && unitOptions.length > 1">
                <BaseSelect
                  v-model="unit"
                  :options="unitOptions"
                  :label="t('labels.logistics.unit')"
                  :variant="BaseSelectVariantsEnum.AFFIX"
                  name="unit"
                  no-label
                />
              </template>
              <span v-else class="base-input__suffix-text">
                {{ t(`labels.logistics.units.${unit}`) }}
              </span>
            </template>
          </FormInput>
        </div>

        <!-- A withdrawal's grade is the stock row's, named in the row it
             picked. -->
        <div v-if="graded && isDeposit" class="col-6">
          <FormInput
            v-model="quality"
            v-bind="qualityProps"
            name="quality"
            :type="InputTypesEnum.NUMBER"
            :rules="validationSchema.quality"
            :label="t('labels.logistics.quality')"
            :min="0"
            :step="1"
            :max="1000"
            no-placeholder
          />
        </div>
      </div>

      <BaseSelect
        v-if="isDeposit && filableContracts.length"
        v-model="contractId"
        name="contract"
        :options="contractOptions"
        :label="t('labels.logistics.towardsContract')"
        data-test="inventory-item-contract"
      />

      <FormFileInput
        v-model="image"
        v-bind="imageProps"
        name="image"
        :label="t('labels.logistics.image')"
        :allowed-types="AllowedFileTypes.IMAGE"
        clearable
      />

      <FormTextarea
        v-model="notes"
        v-bind="notesProps"
        name="notes"
        :label="t('labels.logistics.notes')"
        :placeholder="t('labels.logistics.notesPlaceholder')"
      />
    </form>

    <template #footer>
      <template v-if="step !== 'form'">
        <Btn
          :variant="BtnVariantsEnum.BARE"
          data-test="item-picker-back"
          @click="showStep('form')"
        >
          {{ t("actions.back") }}
        </Btn>
        <Btn
          v-if="step === 'crafting' && crafted"
          :variant="BtnVariantsEnum.BARE"
          data-test="crafting-clear"
          @click="removeCrafting"
        >
          {{ t("actions.blueprint.removeCrafting") }}
        </Btn>
        <Btn
          v-if="step === 'crafting'"
          :disabled="!craftingCanApply"
          data-test="crafting-apply"
          @click="applyCrafting"
        >
          {{ t("actions.blueprint.apply") }}
        </Btn>
      </template>
      <Btn
        v-else
        :type="BtnTypesEnum.SUBMIT"
        form="create-inventory-item-form"
        :loading="submitting"
      >
        {{
          isDeposit
            ? t("actions.logistics.deposit")
            : t("actions.logistics.withdraw")
        }}
      </Btn>
    </template>
  </Modal>
</template>
