<script lang="ts">
export default {
  name: "CargoGridsLoadModal",
};
</script>

<script lang="ts" setup>
import Modal from "@/shared/components/AppModal/Inner/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import {
  BtnSizesEnum,
  BtnTypesEnum,
  BtnVariantsEnum,
} from "@/shared/components/base/Btn/types";
import BtnGroup from "@/shared/components/base/BtnGroup/index.vue";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import { InputTypesEnum } from "@/shared/components/base/FormInput/types";
import BaseSelect, {
  type BaseSelectParams,
} from "@/shared/components/base/Select/index.vue";
import {
  CARGO_SIZES,
  CargoSetModesEnum,
  MAX_QUANTITY,
  packItems,
  packSet,
  type CargoSet,
} from "@/frontend/components/CargoGrids/cargoSets";
import { useCargoCommodities } from "@/frontend/composables/useCargoCommodities";
import { useCargoItems } from "@/frontend/composables/useCargoItems";
import {
  commodities as fetchCommodities,
  type Commodities,
  type Commodity,
} from "@/services/fyApi";
import { useModalDirty } from "@/shared/components/AppModal/dirty";
import { useComlink } from "@/shared/composables/useComlink";
import { useI18n } from "@/shared/composables/useI18n";

type Props = {
  sets: CargoSet[];
  // The largest container any ship on the grid takes.
  maxSize?: number;
  // What the one ship on the grid holds; several are each loaded in full.
  capacity?: { ship: string; scu: number };
  onLoad: (sets: CargoSet[]) => void;
};

const props = withDefaults(defineProps<Props>(), {
  maxSize: undefined,
  capacity: undefined,
});

type Draft = Omit<CargoSet, "quantity" | "commodity"> & {
  id: number;
  commodity: string | null;
  // Empty while nothing is typed.
  quantity: number | string | null;
};

const { t } = useI18n();

const comlink = useComlink();

const NEW_SET_SIZE = 8;

let lastId = 0;

const newDraft = (): Draft => ({
  id: ++lastId,
  commodity: null,
  mode: CargoSetModesEnum.AMOUNT,
  quantity: null,
  size: Math.min(NEW_SET_SIZE, props.maxSize ?? NEW_SET_SIZE),
});

const drafts = ref<Draft[]>(
  props.sets.length
    ? props.sets.map((set) => ({
        ...set,
        id: ++lastId,
        commodity: set.commodity ?? null,
      }))
    : [newDraft()],
);

const { nameOf, sizesOf } = useCargoCommodities(() =>
  drafts.value.map(({ commodity }) => commodity ?? undefined),
);

const { itemOf } = useCargoItems(() => drafts.value.map(({ item }) => item));

const toSet = ({ item, commodity, mode, quantity, size }: Draft): CargoSet => ({
  ...(item && { item }),
  commodity: commodity ?? undefined,
  mode,
  quantity: Number(quantity) || 0,
  size,
});

const rows = computed(() =>
  drafts.value.map((draft) => {
    const set = toSet(draft);
    const sizes = sizesOf(set.commodity);

    return {
      draft,
      name: set.item && (itemOf(set.item)?.name ?? set.item.slug),
      packed: set.item ? packItems(set, itemOf(set.item)) : packSet(set, sizes),
      sizes: [...CARGO_SIZES].reverse().map((size) => ({
        size,
        unavailable: unavailable(size, sizes, set.commodity),
      })),
    };
  }),
);

const unavailable = (size: number, sizes: number[], commodity?: string) => {
  if (commodity && !sizes.includes(size)) {
    return t("labels.cargoGridViewer.load.notForCommodity", {
      commodity: nameOf(commodity),
    });
  }

  if (props.maxSize && size > props.maxSize) {
    return t("labels.cargoGridViewer.load.notForShip");
  }

  return undefined;
};

const total = computed(() =>
  rows.value.reduce((sum, { packed }) => sum + packed.scu, 0),
);

const count = computed(() =>
  rows.value.reduce((sum, { packed }) => sum + packed.count, 0),
);

const summary = computed(() =>
  props.capacity
    ? t("labels.cargoGridViewer.load.ofCapacity", {
        ship: props.capacity.ship,
        scu: total.value,
        capacity: props.capacity.scu,
      })
    : t("labels.cargoGridViewer.load.total", { scu: total.value }),
);

const overCapacity = computed(
  () => !!props.capacity && total.value > props.capacity.scu,
);

// Only the sets that load something.
const result = computed(() =>
  rows.value
    .filter(({ packed }) => packed.count > 0)
    .map(({ draft, packed }) => ({
      ...toSet(draft),
      quantity: Math.min(Math.floor(Number(draft.quantity)), MAX_QUANTITY),
      size: packed.size,
    })),
);

const atOpen = JSON.stringify(drafts.value);

useModalDirty(() => JSON.stringify(drafts.value) !== atOpen);

const add = () => {
  drafts.value.push(newDraft());
};

const remove = (id: number) => {
  drafts.value = drafts.value.filter((draft) => draft.id !== id);
};

const fetchOptions = ({ search, page, missing }: BaseSelectParams<Commodity>) =>
  fetchCommodities({
    page: String(page ?? 1),
    perPage: "48",
    q: missing
      ? { slugIn: [String(missing)] }
      : { nameCont: search || undefined },
  });

const formatOptions = (response: Commodities) =>
  response.items.map(({ slug, name }) => ({ value: slug, label: name }));

const submit = () => {
  props.onLoad(result.value);
  comlink.emit("close-modal", true);
};
</script>

<template>
  <Modal :title="t('labels.cargoGridViewer.load.title')">
    <form id="cargo-grids-load-form" class="load" @submit.prevent="submit">
      <div
        v-for="{ draft, name, packed, sizes } in rows"
        :key="draft.id"
        class="set"
        data-test="cargo-set"
      >
        <div class="set__row">
          <div class="set__commodity">
            <strong v-if="name" data-test="cargo-set-item">{{ name }}</strong>
            <BaseSelect
              v-else
              v-model="draft.commodity"
              :name="`cargo-commodity-${draft.id}`"
              :label="t('labels.cargoGridViewer.load.anyCargo')"
              :query-fn="fetchOptions"
              :query-response-formatter="formatOptions"
              no-label
              searchable
              paginated
            />
          </div>
          <BtnGroup
            v-if="!draft.item"
            segmented
            :aria-label="t('labels.cargoGridViewer.load.measuredBy')"
          >
            <Btn
              :active="draft.mode === CargoSetModesEnum.AMOUNT"
              data-test="cargo-set-amount"
              @click="draft.mode = CargoSetModesEnum.AMOUNT"
            >
              {{ t("labels.cargoGridViewer.load.amount") }}
            </Btn>
            <Btn
              :active="draft.mode === CargoSetModesEnum.COUNT"
              data-test="cargo-set-count"
              @click="draft.mode = CargoSetModesEnum.COUNT"
            >
              {{ t("labels.cargoGridViewer.load.containers") }}
            </Btn>
          </BtnGroup>
          <Btn
            v-tooltip="t('actions.remove')"
            :variant="BtnVariantsEnum.BARE"
            :aria-label="t('actions.remove')"
            data-test="cargo-set-remove"
            @click="remove(draft.id)"
          >
            <i class="fa-light fa-trash" />
          </Btn>
        </div>

        <div class="set__row">
          <div class="set__quantity">
            <FormInput
              v-model.number="draft.quantity"
              :name="`cargo-quantity-${draft.id}`"
              :label="
                draft.mode === CargoSetModesEnum.AMOUNT
                  ? t('labels.cargoGridViewer.load.amountInScu')
                  : t('labels.cargoGridViewer.load.howMany')
              "
              :type="InputTypesEnum.NUMBER"
              :min="0"
              :max="MAX_QUANTITY"
              :step="1"
              no-placeholder
            />
          </div>
          <div
            v-if="!draft.item"
            class="set__sizes"
            role="group"
            :aria-labelledby="`cargo-sizes-${draft.id}`"
          >
            <span :id="`cargo-sizes-${draft.id}`" class="set__label">
              {{
                draft.mode === CargoSetModesEnum.AMOUNT
                  ? t("labels.cargoGridViewer.load.largest")
                  : t("labels.cargoGridViewer.load.size")
              }}
            </span>
            <div class="set__size-list">
              <!-- The tooltip hangs on the wrapper: a disabled button
                   dispatches no pointer events. -->
              <span
                v-for="{ size, unavailable: reason } in sizes"
                :key="size"
                v-tooltip="reason"
              >
                <Btn
                  :active="packed.size === size"
                  :disabled="!!reason"
                  :data-test="`cargo-set-size-${size}`"
                  @click="draft.size = size"
                >
                  {{ size }}
                </Btn>
              </span>
            </div>
          </div>
        </div>

        <p class="set__result" aria-live="polite" data-test="cargo-set-result">
          <span v-if="!packed.count" class="set__quiet">
            {{ t("labels.cargoGridViewer.load.nothing") }}
          </span>
          <template v-else>
            <span
              v-for="part in packed.parts"
              :key="part.size"
              class="set__part"
            >
              {{ part.quantity }} &times;
              {{ t("labels.cargoGridViewer.load.total", { scu: part.size }) }}
            </span>
            <span class="set__quiet">
              =
              {{ t("labels.cargoGridViewer.load.total", { scu: packed.scu }) }}
            </span>
          </template>
          <span v-if="packed.leftOver" class="set__warning">
            {{
              t("labels.cargoGridViewer.load.leftOver", {
                scu: packed.leftOver,
              })
            }}
          </span>
        </p>
      </div>

      <div>
        <Btn data-test="cargo-set-add" @click="add">
          <i class="fa-light fa-plus" />
          {{ t("labels.cargoGridViewer.load.add") }}
        </Btn>
      </div>
    </form>

    <template #footer-start>
      <span
        class="load-summary"
        :class="{ 'load-summary--over': overCapacity }"
        data-test="cargo-load-summary"
      >
        <strong>{{ summary }}</strong>
        <span>
          {{ t("labels.cargoGridViewer.load.containerCount", { count }) }}
        </span>
      </span>
    </template>

    <template #footer>
      <Btn
        :variant="BtnVariantsEnum.BARE"
        :size="BtnSizesEnum.LG"
        @click="comlink.emit('close-modal')"
      >
        {{ t("actions.cancel") }}
      </Btn>
      <Btn
        :type="BtnTypesEnum.SUBMIT"
        :size="BtnSizesEnum.LG"
        form="cargo-grids-load-form"
        data-test="cargo-load-submit"
      >
        {{ t("labels.cargoGridViewer.load.submit") }}
      </Btn>
    </template>
  </Modal>
</template>

<style lang="scss" scoped>
@import "./index.scss";
</style>
