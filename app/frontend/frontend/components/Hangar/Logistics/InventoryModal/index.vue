<script lang="ts">
export default {
  name: "HangarLogisticsInventoryModal",
};
</script>

<script lang="ts" setup>
import LocationInput from "@/shared/components/LocationInput/index.vue";
import InventoryCapacityFields from "@/frontend/components/Logistics/InventoryCapacityFields/index.vue";
import {
  capacityPayload,
  capacityValues,
} from "@/frontend/components/Logistics/InventoryCapacityFields/capacity";
import { useForm } from "vee-validate";
import Modal from "@/shared/components/AppModal/Inner/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import {
  BtnTonesEnum,
  BtnTypesEnum,
  BtnVariantsEnum,
} from "@/shared/components/base/Btn/types";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import FormTextarea from "@/shared/components/base/FormTextarea/index.vue";
import FormFileInput from "@/shared/components/base/FormFileInput/index.vue";
import { AllowedFileTypes } from "@/shared/components/DirectUpload/types";
import { useI18n } from "@/shared/composables/useI18n";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { useComlink } from "@/shared/composables/useComlink";
import { useModalDirty } from "@/shared/components/AppModal/dirty";
import { useFormDirty } from "@/shared/composables/useFormDirty";
import { inventoryDefaultImage } from "@/frontend/composables/useInventoryImage";
import type { InventoryPanelRecord } from "@/frontend/types/logistics";
import {
  type HangarInventory,
  getHangarInventoriesQueryKey,
  useCreateHangarInventory,
  useDestroyHangarInventory,
  useUpdateHangarInventory,
} from "@/services/fyApi";
import { useInventoryDestroy } from "@/frontend/composables/useInventoryDestroy";

type Props = {
  inventory?: HangarInventory;
};

const props = defineProps<Props>();

const { t } = useI18n();
const { displaySuccess, displayAlert } = useAppNotifications();
const comlink = useComlink();

const isEdit = computed(() => !!props.inventory);
const submitting = ref(false);

// Every user keeps their personal inventory; the API refuses to delete it.
const deletable = computed(() => isEdit.value && !props.inventory?.personal);

// A ship's inventory is its ship's hold, which says how much it takes.
const measurable = computed(() => !props.inventory?.vehicle);

const validationSchema = {
  name: "required|min:2",
};

const initialValues = {
  name: props.inventory?.name ?? "",
  description: props.inventory?.description ?? "",
  location: props.inventory?.location ?? "",
  locationId: props.inventory?.linkedLocation?.id ?? null,
  image: undefined as string | undefined,
  imagePreset: props.inventory?.imagePreset ?? null,
  ...capacityValues(props.inventory),
};

const { defineField, handleSubmit, setFieldError, values } = useForm({
  initialValues,
});

useModalDirty(useFormDirty(values, initialValues));

const [name, nameProps] = defineField("name");
const [description, descriptionProps] = defineField("description");
const [location] = defineField("location");
const [locationId] = defineField("locationId");
const [image, imageProps] = defineField("image");
const [imagePreset] = defineField("imagePreset");
const [capacityScu] = defineField("capacityScu");
const [dimensionX] = defineField("dimensionX");
const [dimensionY] = defineField("dimensionY");
const [dimensionZ] = defineField("dimensionZ");

/*
 * What the field should show in place. `FormFileInput` draws an image from
 * `smallUrl`, which the serializer only emits for an attachment it could build
 * representations for -- so there are three cases, not two:
 *
 *   sized attachment  -> nothing here; the field draws it itself
 *   original only     -> the original, which is still the picture somebody
 *                        uploaded and must not be replaced by fallback art
 *   nothing attached  -> whatever the panel would fall back to
 */
const defaultImage = computed(() => {
  if (!props.inventory) return undefined;

  const image = props.inventory.image;

  if (image?.smallUrl) return undefined;
  if (image?.url) return image.url;

  return inventoryDefaultImage(props.inventory as InventoryPanelRecord);
});

const createMutation = useCreateHangarInventory();
const updateMutation = useUpdateHangarInventory();

const destroyMutation = useDestroyHangarInventory();

const { deleting, destroyInventory } = useInventoryDestroy({
  inventory: () => props.inventory,
  destroy: () => destroyMutation.mutateAsync({ slug: props.inventory!.slug }),
  listKey: () => getHangarInventoriesQueryKey(),
  onDeleted: () => {
    comlink.emit("hangar-inventory-deleted", props.inventory!.slug);
    comlink.emit("close-modal", true);
  },
});

const onSubmit = handleSubmit(async (values) => {
  const capacity = capacityPayload(values);

  if (capacity.incomplete.length) {
    capacity.incomplete.forEach((name) =>
      setFieldError(name, t("messages.logistics.inventory.roomIncomplete")),
    );
    return;
  }

  submitting.value = true;

  const data = {
    name: values.name,
    description: values.description || undefined,
    // Null rather than left out: a cleared field clears the text, not just
    // the link beside it.
    location: values.location || null,
    locationId: values.locationId ?? null,
    // Passed through rather than coerced: `undefined` keeps what is attached,
    // `null` is the field saying it was cleared, and a signed id replaces it.
    image: values.image,
    imagePreset: values.imagePreset,
    ...(measurable.value ? capacity.data : {}),
  };

  const mutation = isEdit.value
    ? updateMutation.mutateAsync({ slug: props.inventory!.slug, data })
    : createMutation.mutateAsync({ data });

  await mutation
    .then(() => {
      displaySuccess({
        text: isEdit.value
          ? t("messages.logistics.inventory.update.success")
          : t("messages.logistics.inventory.create.success"),
      });
      comlink.emit(
        isEdit.value ? "hangar-inventory-updated" : "hangar-inventory-created",
      );
      comlink.emit("close-modal", true);
    })
    .catch(() => {
      displayAlert({
        text: isEdit.value
          ? t("messages.logistics.inventory.update.failure")
          : t("messages.logistics.inventory.create.failure"),
      });
    })
    .finally(() => {
      submitting.value = false;
    });
});
</script>

<template>
  <Modal
    :title="
      isEdit
        ? t('headlines.logistics.editInventory')
        : t('headlines.logistics.createInventory')
    "
  >
    <form id="hangar-inventory-form" @submit.prevent="onSubmit">
      <!-- The picture already standing in for this inventory, so the field
           shows what it is replacing rather than an empty dropzone. See
           `defaultImage` for which of the three cases each is.

           No filter on the catalogue: an inventory is not a kind of thing the
           way a mission or a contract is, so there is nothing to narrow it by
           and every picture is offered at once. -->
      <FormFileInput
        v-model="image"
        v-model:preset-value="imagePreset"
        v-bind="imageProps"
        :file="inventory?.image"
        :preview-src="defaultImage"
        name="image"
        :label="t('labels.logistics.image')"
        :allowed-types="AllowedFileTypes.IMAGE"
        preset-catalogue="inventories"
        clearable
      />
      <FormInput
        v-model="name"
        v-bind="nameProps"
        name="name"
        translation-key="logistics.inventoryName"
        :rules="validationSchema.name"
        :label="t('labels.logistics.inventoryName')"
        :readonly="inventory?.personal"
        :info="
          inventory?.personal
            ? t('labels.logistics.personalInventoryNameLocked')
            : undefined
        "
      />
      <FormTextarea
        v-model="description"
        v-bind="descriptionProps"
        name="description"
        translation-key="logistics.description"
        :label="t('labels.logistics.description')"
      />
      <LocationInput
        v-model="location"
        v-model:location-id="locationId"
        :linked="inventory?.linkedLocation"
        name="location"
        translation-key="logistics.location"
        :label="t('labels.logistics.location')"
      />
      <InventoryCapacityFields
        v-if="measurable"
        v-model:capacity-scu="capacityScu"
        v-model:dimension-x="dimensionX"
        v-model:dimension-y="dimensionY"
        v-model:dimension-z="dimensionZ"
      />
    </form>

    <template v-if="deletable" #footer-start>
      <Btn
        :variant="BtnVariantsEnum.BARE"
        :tone="BtnTonesEnum.DANGER"
        :confirm="t('messages.logistics.inventory.destroy.confirm')"
        :loading="deleting"
        :disabled="submitting"
        data-test="inventory-destroy"
        @click="destroyInventory"
      >
        <i class="fa-light fa-trash" />
        {{ t("actions.delete") }}
      </Btn>
    </template>
    <template #footer>
      <Btn
        :type="BtnTypesEnum.SUBMIT"
        form="hangar-inventory-form"
        :loading="submitting"
        :disabled="deleting"
        data-test="inventory-save"
      >
        {{ t("actions.save") }}
      </Btn>
    </template>
  </Modal>
</template>
