<script lang="ts">
export default {
  name: "FleetLogisticsInventoryModal",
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
import BaseSelect from "@/shared/components/base/Select/index.vue";
import SquadronSelect from "@/frontend/components/Fleets/Squadrons/SquadronSelect/index.vue";
import { useSquadronVisibility } from "@/frontend/composables/useSquadronVisibility";
import { useI18n } from "@/shared/composables/useI18n";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { useComlink } from "@/shared/composables/useComlink";
import { useModalDirty } from "@/shared/components/AppModal/dirty";
import { useFormDirty } from "@/shared/composables/useFormDirty";
import { inventoryDefaultImage } from "@/frontend/composables/useInventoryImage";
import type { InventoryPanelRecord } from "@/frontend/types/logistics";
import {
  type Fleet,
  type FleetInventory,
  type FleetMember,
  type FilterOption,
  fleetMembers as fetchFleetMembers,
  getFleetInventoriesQueryKey,
  useCreateFleetInventory,
  useDestroyFleetInventory,
  useUpdateFleetInventory,
} from "@/services/fyApi";
import { useInventoryDestroy } from "@/frontend/composables/useInventoryDestroy";
import { type BaseSelectParams } from "@/shared/components/base/Select/index.vue";

type Props = {
  fleet: Fleet;
  inventory?: FleetInventory;
  deletable?: boolean;
};

const props = withDefaults(defineProps<Props>(), {
  inventory: undefined,
  deletable: false,
});

const { t } = useI18n();
const { displaySuccess, displayAlert } = useAppNotifications();
const comlink = useComlink();

const isEdit = computed(() => !!props.inventory);
const submitting = ref(false);

const validationSchema = {
  name: "required|min:2",
};

const initialValues = {
  name: props.inventory?.name ?? "",
  description: props.inventory?.description ?? "",
  visibility: props.inventory?.visibility ?? "members_only",
  fleetSquadronIds: (props.inventory?.fleetSquadrons ?? []).map(
    (squadron) => squadron.id,
  ),
  location: props.inventory?.location ?? "",
  locationId: props.inventory?.linkedLocation?.id ?? null,
  image: undefined as string | undefined,
  imagePreset: props.inventory?.imagePreset ?? null,
  managedBy: props.inventory?.manager?.id ?? (undefined as string | undefined),
  ...capacityValues(props.inventory),
};

const { defineField, handleSubmit, setFieldError, values } = useForm({
  initialValues,
});

useModalDirty(useFormDirty(values, initialValues));

const [name, nameProps] = defineField("name");
const [description, descriptionProps] = defineField("description");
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
const [visibility, visibilityProps] = defineField("visibility");
const [fleetSquadronIds] = defineField("fleetSquadronIds");

// The squadron list is the other half of the squadron visibility, so it is
// only asked for when that is what is chosen.
const restrictedToSquadrons = computed(
  () => visibility.value === "squadron_only",
);
const [location] = defineField("location");
const [locationId] = defineField("locationId");
const [managedBy] = defineField("managedBy");

const { withSquadronChoice } = useSquadronVisibility(
  () => props.fleet,
  "squadron_only",
  visibility,
);

const visibilityOptions = computed<FilterOption[]>(() =>
  withSquadronChoice([
    {
      value: "members_only",
      label: t("labels.logistics.visibilities.members_only"),
    },
    {
      value: "officers_only",
      label: t("labels.logistics.visibilities.officers_only"),
    },
    {
      value: "squadron_only",
      label: t("labels.logistics.visibilities.squadron_only"),
    },
  ]),
);

const fetchMembers = (params: BaseSelectParams<FilterOption>) => {
  return fetchFleetMembers(props.fleet.slug, {
    q: {
      usernameCont: params.search || undefined,
      stateIn: ["accepted"],
    },
  });
};

const formatMembers = (response: { items: FleetMember[] }) => {
  return (response.items || []).map((m) => ({
    label: m.username,
    value: m.userId || "",
  }));
};

const createMutation = useCreateFleetInventory();
const updateMutation = useUpdateFleetInventory();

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
    visibility: values.visibility as
      | "members_only"
      | "officers_only"
      | "squadron_only",
    // Cleared when the visibility is not the squadron one, so switching away
    // does not leave a restriction the form no longer shows.
    fleetSquadronIds: restrictedToSquadrons.value
      ? (values.fleetSquadronIds ?? [])
      : [],
    // Null rather than left out: a cleared field clears the text, not just
    // the link beside it.
    location: values.location || null,
    locationId: values.locationId ?? null,
    // Passed through rather than coerced: `undefined` keeps what is attached,
    // `null` is the field saying it was cleared, and a signed id replaces it.
    image: values.image,
    imagePreset: values.imagePreset,
    managedBy: values.managedBy || undefined,
    ...capacity.data,
  };

  const mutation = isEdit.value
    ? updateMutation.mutateAsync({
        fleetSlug: props.fleet.slug,
        slug: props.inventory!.slug,
        data,
      })
    : createMutation.mutateAsync({
        fleetSlug: props.fleet.slug,
        data,
      });

  await mutation
    .then(() => {
      displaySuccess({
        text: isEdit.value
          ? t("messages.logistics.inventory.update.success")
          : t("messages.logistics.inventory.create.success"),
      });
      comlink.emit(
        isEdit.value ? "fleet-inventory-updated" : "fleet-inventory-created",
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

const destroyMutation = useDestroyFleetInventory();

const { deleting, destroyInventory } = useInventoryDestroy({
  inventory: () => props.inventory,
  destroy: () =>
    destroyMutation.mutateAsync({
      fleetSlug: props.fleet.slug,
      slug: props.inventory!.slug,
    }),
  listKey: () => getFleetInventoriesQueryKey(props.fleet.slug),
  onDeleted: () => {
    comlink.emit("fleet-inventory-deleted", props.inventory!.slug);
    comlink.emit("close-modal", true);
  },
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
    <form id="inventory-form" @submit.prevent="onSubmit">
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
      <BaseSelect
        v-model="visibility"
        v-bind="visibilityProps"
        name="visibility"
        :options="visibilityOptions"
        :label="t('labels.logistics.visibility')"
        :searchable="false"
      />
      <SquadronSelect
        v-if="restrictedToSquadrons"
        v-model="fleetSquadronIds"
        :fleet="props.fleet"
        :assigned="props.inventory?.fleetSquadrons"
      />
      <BaseSelect
        v-model="managedBy"
        :query-fn="fetchMembers"
        :query-response-formatter="formatMembers"
        :label="t('labels.logistics.managedBy')"
        name="managedBy"
        :searchable="true"
        :nullable="true"
      />
      <InventoryCapacityFields
        v-model:capacity-scu="capacityScu"
        v-model:dimension-x="dimensionX"
        v-model:dimension-y="dimensionY"
        v-model:dimension-z="dimensionZ"
      />
    </form>

    <template v-if="isEdit && deletable" #footer-start>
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
        form="inventory-form"
        :loading="submitting"
        :disabled="deleting"
      >
        {{ t("actions.save") }}
      </Btn>
    </template>
  </Modal>
</template>
