<script lang="ts">
export default {
  name: "FleetAwardTrackModal",
};
</script>

<script lang="ts" setup>
import { useForm } from "vee-validate";
import Modal from "@/shared/components/AppModal/Inner/index.vue";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import { BtnTypesEnum } from "@/shared/components/base/Btn/types";
import { useModalDirty } from "@/shared/components/AppModal/dirty";
import { useFormDirty } from "@/shared/composables/useFormDirty";
import { useI18n } from "@/shared/composables/useI18n";
import { useComlink } from "@/shared/composables/useComlink";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { validationErrorFrom } from "@/shared/utils/ApiErrors";
import {
  useCreateFleetAwardTrack,
  useUpdateFleetAwardTrack,
  type FleetAwardTrack,
  type FleetAwardTrackInput,
} from "@/services/fyApi";

type Props = {
  fleetSlug: string;
  track?: FleetAwardTrack;
};

const props = withDefaults(defineProps<Props>(), {
  track: undefined,
});

const { t } = useI18n();

const comlink = useComlink();

const { displaySuccess, displayAlert } = useAppNotifications();

const initialValues: FleetAwardTrackInput = { name: props.track?.name ?? "" };

const { defineField, handleSubmit, setErrors, values } =
  useForm<FleetAwardTrackInput>({ initialValues });

useModalDirty(useFormDirty(values, initialValues));

const [name, nameProps] = defineField("name");

const createMutation = useCreateFleetAwardTrack();

const updateMutation = useUpdateFleetAwardTrack();

const submitting = ref(false);

const formId = `fleet-award-track-${props.track?.id ?? "new"}`;

const onSubmit = handleSubmit(async (formValues) => {
  submitting.value = true;

  const request = props.track
    ? updateMutation.mutateAsync({
        fleetSlug: props.fleetSlug,
        id: props.track.id,
        data: formValues,
      })
    : createMutation.mutateAsync({
        fleetSlug: props.fleetSlug,
        data: formValues,
      });

  await request
    .then(() => {
      comlink.emit("fleet-awards-update");
      comlink.emit("close-modal", true);

      displaySuccess({ text: t("fleetAwards.messages.save.success") });
    })
    .catch((error) => {
      const { message, formErrors } = validationErrorFrom(error);

      setErrors(formErrors);

      displayAlert({
        text: message || t("fleetAwards.messages.save.failure"),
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
      track
        ? t('fleetAwards.headlines.edit', { name: track.name })
        : t('fleetAwards.headlines.newTrack')
    "
  >
    <form :id="formId" @submit.prevent="onSubmit">
      <FormInput
        v-model="name"
        v-bind="nameProps"
        name="name"
        rules="required|max:255"
        :label="t('fleetAwards.labels.name')"
        :placeholder="t('fleetAwards.labels.trackPlaceholder')"
        :autofocus="true"
      />
    </form>
    <template #footer>
      <Btn :type="BtnTypesEnum.SUBMIT" :form="formId" :loading="submitting">
        {{ t("actions.save") }}
      </Btn>
    </template>
  </Modal>
</template>
