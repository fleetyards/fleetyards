<script lang="ts">
export default {
  name: "StarmapMarkerModal",
};
</script>

<script lang="ts" setup>
import { useQueryClient } from "@tanstack/vue-query";
import { useForm } from "vee-validate";
import { v4 as uuidv4 } from "uuid";
import Modal from "@/shared/components/AppModal/Inner/index.vue";
import { useModalDirty } from "@/shared/components/AppModal/dirty";
import Btn from "@/shared/components/base/Btn/index.vue";
import { BtnTypesEnum } from "@/shared/components/base/Btn/types";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import BaseSelect from "@/shared/components/base/Select/index.vue";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { useComlink } from "@/shared/composables/useComlink";
import { useFormDirty } from "@/shared/composables/useFormDirty";
import { useI18n } from "@/shared/composables/useI18n";
import { validationErrorFrom } from "@/shared/utils/ApiErrors";
import {
  type Marker,
  MarkerKindEnum,
  getMarkersQueryKey,
  useUpdateMarker,
} from "@/services/fyApi";
import {
  MARKER_SYSTEMS,
  type MarkerSystem,
  parseCoordinates,
  positionAt,
  systemAt,
} from "../markerPosition";

type Props = {
  // Without one, a new marker is added.
  marker?: Marker;
  // The system open on the map.
  system?: string | null;
};

const props = defineProps<Props>();

const { t } = useI18n();
const { displaySuccess, displayAlert } = useAppNotifications();
const comlink = useComlink();
const queryClient = useQueryClient();

const initialValues = {
  name: props.marker?.name ?? "",
  kind: props.marker?.kind ?? MarkerKindEnum.SPOT,
  note: props.marker?.note ?? "",
  coordinates: "",
  system: MARKER_SYSTEMS.find((id) => id === props.system) ?? MARKER_SYSTEMS[0],
};

const { defineField, handleSubmit, values } = useForm({ initialValues });

useModalDirty(useFormDirty(values, initialValues));

const [name, nameProps] = defineField("name");
const [kind] = defineField("kind");
const [note, noteProps] = defineField("note");
const [coordinates, coordinatesProps] = defineField("coordinates");
const [system] = defineField("system");

const kindOptions = computed(() =>
  Object.values(MarkerKindEnum).map((value) => ({
    value,
    label: t(`starmap.markers.kinds.${value}`),
  })),
);

// The names of systems are the same in every language.
const systemOptions = MARKER_SYSTEMS.map((value) => ({
  value,
  label: value.charAt(0).toUpperCase() + value.slice(1),
}));

// Near a planet or moon the coordinates say which system they are in.
const needsSystem = computed(() => {
  const pos = parseCoordinates(coordinates.value ?? "");
  return !!pos && !systemAt(pos);
});

const readable = (value: string | number | null) =>
  !!parseCoordinates(String(value ?? "")) ||
  t("starmap.markers.form.coordinatesInvalid");

const { mutateAsync: update, isPending: saving } = useUpdateMarker();

// Kept for another try: if only the answer got lost, it is the same marker.
const id = props.marker?.id ?? uuidv4();

const onSubmit = handleSubmit(async (form) => {
  if (saving.value) return;

  const pos = parseCoordinates(form.coordinates ?? "");
  const position =
    props.marker?.position ??
    (pos && positionAt(pos, form.system as MarkerSystem));
  if (!position) return;

  try {
    // Everything each time: what is left out would be cleared.
    await update({
      id,
      data: {
        name: form.name,
        kind: form.kind,
        note: form.note ?? "",
        near: props.marker?.near ?? null,
        ship: props.marker?.ship ?? null,
        received: props.marker?.received ?? false,
        position,
      },
    });
  } catch (error) {
    // Says why, such as that there are too many already.
    const { errors, message } = validationErrorFrom(error);
    displayAlert({
      text:
        errors[0]?.messages[0]?.message ||
        message ||
        t("starmap.markers.form.failed"),
    });
    return;
  }

  void queryClient.invalidateQueries({ queryKey: getMarkersQueryKey() });
  displaySuccess({
    text: t("starmap.markers.form.saved", { name: form.name }),
  });
  comlink.emit("close-modal", true);
});
</script>

<template>
  <Modal
    :eyebrow="marker?.name"
    :title="
      marker ? t('starmap.markers.form.edit') : t('starmap.markers.form.add')
    "
    :loading="saving"
  >
    <form
      id="starmap-marker"
      class="starmap-marker-form"
      @submit.prevent="onSubmit"
    >
      <FormInput
        v-model="name"
        v-bind="nameProps"
        name="name"
        rules="required|max:60"
        :label="t('starmap.markers.form.name')"
        autofocus
        no-placeholder
      />
      <BaseSelect
        v-model="kind"
        name="kind"
        :options="kindOptions"
        :label="t('starmap.markers.form.kind')"
        :nullable="false"
        unsorted
      />
      <FormInput
        v-model="note"
        v-bind="noteProps"
        name="note"
        rules="max:200"
        :label="t('starmap.markers.form.note')"
        no-placeholder
      />
      <template v-if="!marker">
        <FormInput
          v-model="coordinates"
          v-bind="coordinatesProps"
          name="coordinates"
          :rules="readable"
          :label="t('starmap.markers.form.coordinates')"
          placeholder="x:… y:… z:…"
          autocomplete="off"
        />
        <BaseSelect
          v-if="needsSystem"
          v-model="system"
          name="system"
          :options="systemOptions"
          :label="t('starmap.markers.form.system')"
          :nullable="false"
          unsorted
        />
        <p class="starmap-marker-form__hint">
          {{ t("starmap.markers.form.hint") }}
        </p>
      </template>
    </form>

    <template #footer>
      <Btn
        :type="BtnTypesEnum.SUBMIT"
        form="starmap-marker"
        :loading="saving"
        data-test="starmap-marker-save"
      >
        {{ t("actions.save") }}
      </Btn>
    </template>
  </Modal>
</template>

<style lang="scss" scoped>
.starmap-marker-form {
  display: flex;
  flex-direction: column;
  gap: 14px;

  &__hint {
    margin: 0;
    color: var(--color-text-dim);
  }
}
</style>
