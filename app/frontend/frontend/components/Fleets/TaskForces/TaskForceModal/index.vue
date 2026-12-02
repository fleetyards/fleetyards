<script lang="ts">
export default {
  name: "FleetTaskForceModal",
};
</script>

<script lang="ts" setup>
import Modal from "@/shared/components/AppModal/Inner/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import { BtnTypesEnum } from "@/shared/components/base/Btn/types";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import FormTextarea from "@/shared/components/base/FormTextarea/index.vue";
import FormMarkdownEditor from "@/shared/components/base/FormMarkdownEditor/index.vue";
import LocationInput from "@/shared/components/LocationInput/index.vue";
import { useForm } from "vee-validate";
import { useI18n } from "@/shared/composables/useI18n";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { useComlink } from "@/shared/composables/useComlink";
import { useModalDirty } from "@/shared/components/AppModal/dirty";
import { useFormDirty } from "@/shared/composables/useFormDirty";
import { validationErrorFrom } from "@/shared/utils/ApiErrors";
import {
  type FleetTaskForce,
  useCreateFleetTaskForce,
  useUpdateFleetTaskForce,
} from "@/services/fyApi";

const SHORT_DESCRIPTION_MAX = 255;

type Props = {
  fleetSlug: string;
  taskForce?: FleetTaskForce;
};

const props = withDefaults(defineProps<Props>(), { taskForce: undefined });

const { t } = useI18n();
const { displaySuccess, displayAlert } = useAppNotifications();
const comlink = useComlink();
const router = useRouter();

const isEdit = computed(() => !!props.taskForce);

const initialValues = {
  name: props.taskForce?.name ?? "",
  shortDescription: props.taskForce?.shortDescription ?? "",
  description: props.taskForce?.description ?? "",
  homeLocation: props.taskForce?.homeLocation?.name ?? "",
  homeLocationId: props.taskForce?.homeLocation?.id ?? null,
};

const { defineField, handleSubmit, values, setErrors } = useForm({
  initialValues,
});

useModalDirty(useFormDirty(values, initialValues));

const [name, nameProps] = defineField("name");
const [shortDescription, shortDescriptionProps] =
  defineField("shortDescription");
const [description, descriptionProps] = defineField("description");
const [homeLocation] = defineField("homeLocation");
const [homeLocationId] = defineField("homeLocationId");

const createMutation = useCreateFleetTaskForce();
const updateMutation = useUpdateFleetTaskForce();

const submitting = ref(false);

const onSubmit = handleSubmit(async (formValues) => {
  submitting.value = true;

  // Only a place picked from the starmap stations a Task Force: free text
  // names no system an op could be matched against.
  const data = {
    name: formValues.name,
    shortDescription: formValues.shortDescription || null,
    description: formValues.description || null,
    homeLocationId: formValues.homeLocationId ?? null,
  };

  const request = isEdit.value
    ? updateMutation.mutateAsync({
        fleetSlug: props.fleetSlug,
        slug: props.taskForce!.slug,
        data,
      })
    : createMutation.mutateAsync({ fleetSlug: props.fleetSlug, data });

  await request
    .then((saved) => {
      displaySuccess({
        text: isEdit.value
          ? t("taskForces.messages.update.success")
          : t("taskForces.messages.create.success"),
      });
      comlink.emit("close-modal", true);

      // A rename changes the slug the page was opened by, so the page moves
      // before anything refetches: the old slug answers nothing any more.
      if (!isEdit.value || saved.slug !== props.taskForce?.slug) {
        void router
          .push({
            name: "fleet-task-force",
            params: { slug: props.fleetSlug, taskForce: saved.slug },
          })
          .then(() => comlink.emit("fleet-task-forces-changed"));
      } else {
        comlink.emit("fleet-task-forces-changed");
      }
    })
    .catch((error) => {
      const { message, formErrors } = validationErrorFrom(error);
      setErrors(formErrors);
      displayAlert({
        text:
          message ||
          (isEdit.value
            ? t("taskForces.messages.update.failure")
            : t("taskForces.messages.create.failure")),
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
      isEdit ? t('taskForces.modal.editTitle') : t('taskForces.modal.newTitle')
    "
  >
    <form id="task-force-form" @submit.prevent="onSubmit">
      <FormInput
        v-model="name"
        v-bind="nameProps"
        name="name"
        rules="required"
        :label="t('taskForces.fields.name')"
      />
      <LocationInput
        v-model="homeLocation"
        v-model:location-id="homeLocationId"
        :linked="taskForce?.homeLocation"
        name="homeLocationId"
        :label="t('taskForces.fields.home')"
      />
      <p class="task-force-form__hint">{{ t("taskForces.fields.homeHint") }}</p>
      <FormTextarea
        v-model="shortDescription"
        v-bind="shortDescriptionProps"
        name="shortDescription"
        :rules="`max:${SHORT_DESCRIPTION_MAX}`"
        :maxlength="SHORT_DESCRIPTION_MAX"
        :label="t('taskForces.fields.shortDescription')"
      />
      <FormMarkdownEditor
        v-model="description"
        v-bind="descriptionProps"
        name="description"
        :label="t('taskForces.fields.description')"
      />
    </form>

    <template #footer>
      <Btn
        :type="BtnTypesEnum.SUBMIT"
        form="task-force-form"
        :loading="submitting"
        data-test="task-force-save"
      >
        {{ t("actions.save") }}
      </Btn>
    </template>
  </Modal>
</template>

<style lang="scss" scoped>
.task-force-form__hint {
  margin-top: -8px;
  color: var(--color-text-dim);
  font-size: 0.8125rem;
}
</style>
