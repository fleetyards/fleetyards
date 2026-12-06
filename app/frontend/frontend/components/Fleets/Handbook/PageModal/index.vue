<script lang="ts">
export default {
  name: "FleetHandbookPageModal",
};
</script>

<script lang="ts" setup>
import { useForm } from "vee-validate";
import { useQueryClient } from "@tanstack/vue-query";
import Modal from "@/shared/components/AppModal/Inner/index.vue";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import FormMarkdownEditor from "@/shared/components/base/FormMarkdownEditor/index.vue";
import BaseSelect from "@/shared/components/base/Select/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import {
  BtnTonesEnum,
  BtnTypesEnum,
  BtnVariantsEnum,
} from "@/shared/components/base/Btn/types";
import { validationErrorFrom } from "@/shared/utils/ApiErrors";
import { useI18n } from "@/shared/composables/useI18n";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { useComlink } from "@/shared/composables/useComlink";
import { useModalDirty } from "@/shared/components/AppModal/dirty";
import { useFormDirty } from "@/shared/composables/useFormDirty";
import { useFeatures } from "@/frontend/composables/useFeatures";
import {
  ALL_MEMBERS,
  restrictionLabel,
  restrictionParams,
  restrictionValue,
} from "@/frontend/components/Fleets/Handbook/restriction";
import {
  FeatureFlagName,
  getFleetHandbookPageQueryKey,
  getFleetHandbookPagesQueryKey,
  useCreateFleetHandbookPage,
  useDestroyFleetHandbookPage,
  useFleetAwardTracks,
  useFleetAwards,
  useFleetRoles,
  useUpdateFleetHandbookPage,
  type FilterOption,
  type Fleet,
  type FleetHandbookPage,
} from "@/services/fyApi";

type Props = {
  fleet: Fleet;
  page?: FleetHandbookPage;
};

const props = withDefaults(defineProps<Props>(), {
  page: undefined,
});

const { t } = useI18n();

const { displaySuccess, displayAlert } = useAppNotifications();

const comlink = useComlink();

const queryClient = useQueryClient();

const { isFleetFeatureEnabled } = useFeatures();

const TITLE_LIMIT = 255;

const BODY_LIMIT = 50000;

const fleetSlug = computed(() => props.fleet.slug);

const awardsEnabled = computed(() =>
  isFleetFeatureEnabled(props.fleet, FeatureFlagName.FLEET_AWARDS),
);

const { data: roles } = useFleetRoles(fleetSlug);

const { data: awards } = useFleetAwards(fleetSlug, {
  query: { enabled: awardsEnabled },
});

const { data: tracks } = useFleetAwardTracks(fleetSlug, {
  query: { enabled: awardsEnabled },
});

// Roles from the top down, then each track's steps from the bottom up: the
// order each is shown in everywhere else.
const restrictionOptions = computed<FilterOption[]>(() => {
  const roleCategory = t("fleetHandbook.fields.roleCategory");

  const roleOptions = (roles.value ?? []).map((role) => ({
    label: t("fleetHandbook.restriction.roleOption", { role: role.name }),
    value: `role:${role.id}`,
    category: roleCategory,
  }));

  const steps = (awards.value?.items ?? []).filter(
    (award) => award.kind === "rank" && award.trackId,
  );

  const stepOptions = (tracks.value?.items ?? []).flatMap((track) =>
    steps
      .filter((award) => award.trackId === track.id)
      .map((award) => ({
        label: t("fleetHandbook.restriction.rank", {
          track: track.name,
          rank: award.name,
        }),
        value: `award:${award.id}`,
        category: track.name,
      })),
  );

  const options = [...roleOptions, ...stepOptions];

  // A step stays listed when the fleet has since turned awards off, so the
  // picker never reads as open to everyone while the page is not.
  const current = restrictionValue(props.page);
  const currentLabel = props.page ? restrictionLabel(props.page, t) : undefined;
  const kept =
    currentLabel && !options.some((option) => option.value === current)
      ? [{ label: currentLabel, value: current }]
      : [];

  return [
    { label: t("fleetHandbook.restriction.all"), value: ALL_MEMBERS },
    ...kept,
    ...options,
  ];
});

type FormValues = { title: string; body: string; restriction: string };

const initialValues: FormValues = {
  title: props.page?.title ?? "",
  body: props.page?.body ?? "",
  restriction: restrictionValue(props.page),
};

const { defineField, handleSubmit, setErrors, values } = useForm<FormValues>({
  initialValues,
});

useModalDirty(useFormDirty(values, initialValues));

const [title, titleProps] = defineField("title");

const [body, bodyProps] = defineField("body");

const [restriction, restrictionProps] = defineField("restriction");

const createMutation = useCreateFleetHandbookPage();

const updateMutation = useUpdateFleetHandbookPage();

const destroyMutation = useDestroyFleetHandbookPage();

const submitting = ref(false);

const formId = computed(() => `fleet-handbook-page-${props.page?.id ?? "new"}`);

const invalidate = (id?: string) => {
  void queryClient.invalidateQueries({
    queryKey: getFleetHandbookPagesQueryKey(fleetSlug.value),
  });

  if (id) {
    void queryClient.invalidateQueries({
      queryKey: getFleetHandbookPageQueryKey(fleetSlug.value, id),
    });
  }
};

const onSubmit = handleSubmit(async (formValues) => {
  submitting.value = true;

  const data = {
    title: formValues.title,
    body: formValues.body,
    ...restrictionParams(formValues.restriction),
  };

  try {
    const saved = props.page
      ? await updateMutation.mutateAsync({
          fleetSlug: fleetSlug.value,
          id: props.page.id,
          data,
        })
      : await createMutation.mutateAsync({ fleetSlug: fleetSlug.value, data });

    invalidate(saved.id);
    comlink.emit("close-modal", true);
    displaySuccess({ text: t("fleetHandbook.messages.saved") });
  } catch (error) {
    const { message, formErrors } = validationErrorFrom(error, {
      minFleetRole: "restriction",
      minFleetAward: "restriction",
    });

    setErrors(formErrors);
    displayAlert({ text: message || t("fleetHandbook.messages.saveFailed") });
  } finally {
    submitting.value = false;
  }
});

const remove = async () => {
  if (!props.page) return;

  submitting.value = true;

  try {
    await destroyMutation.mutateAsync({
      fleetSlug: fleetSlug.value,
      id: props.page.id,
    });

    invalidate();
    comlink.emit("fleet-handbook-page-removed", props.page.id);
    comlink.emit("close-modal", true);
    displaySuccess({ text: t("fleetHandbook.messages.removed") });
  } catch {
    displayAlert({ text: t("fleetHandbook.messages.removeFailed") });
  } finally {
    submitting.value = false;
  }
};
</script>

<template>
  <Modal :title="page ? t('fleetHandbook.edit') : t('fleetHandbook.create')">
    <form :id="formId" @submit.prevent="onSubmit">
      <FormInput
        v-model="title"
        v-bind="titleProps"
        name="title"
        rules="required"
        :maxlength="TITLE_LIMIT"
        :label="t('fleetHandbook.fields.title')"
      />
      <BaseSelect
        v-model="restriction"
        v-bind="restrictionProps"
        name="restriction"
        :options="restrictionOptions"
        :label="t('fleetHandbook.fields.restriction')"
        :nullable="false"
        unsorted
        data-test="fleet-handbook-restriction"
      />
      <p class="fleet-handbook-modal__hint">
        {{ t("fleetHandbook.fields.restrictionHint") }}
      </p>
      <FormMarkdownEditor
        v-model="body"
        v-bind="bodyProps"
        name="body"
        :maxlength="BODY_LIMIT"
        :label="t('fleetHandbook.fields.body')"
      />
    </form>
    <template v-if="page" #footer-start>
      <Btn
        :variant="BtnVariantsEnum.BARE"
        :tone="BtnTonesEnum.DANGER"
        :disabled="submitting"
        :confirm="t('fleetHandbook.confirmRemove')"
        data-test="fleet-handbook-remove"
        @click="remove"
      >
        {{ t("actions.delete") }}
      </Btn>
    </template>
    <template #footer>
      <Btn :variant="BtnVariantsEnum.BARE" @click="comlink.emit('close-modal')">
        {{ t("actions.cancel") }}
      </Btn>
      <Btn
        :type="BtnTypesEnum.SUBMIT"
        :form="formId"
        :loading="submitting"
        data-test="fleet-handbook-save"
      >
        {{ t("actions.save") }}
      </Btn>
    </template>
  </Modal>
</template>

<style lang="scss" scoped>
.fleet-handbook-modal__hint {
  margin-top: -8px;
  font-size: 0.85rem;
  opacity: 0.7;
}
</style>
