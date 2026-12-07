<script lang="ts">
export default {
  name: "FilteredListSavedFilterNameModal",
};
</script>

<script lang="ts" setup>
import { useForm } from "vee-validate";
import { useQueryClient } from "@tanstack/vue-query";
import Modal from "@/shared/components/AppModal/Inner/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import { BtnTypesEnum } from "@/shared/components/base/Btn/types";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { useComlink } from "@/shared/composables/useComlink";
import { useModalDirty } from "@/shared/components/AppModal/dirty";
import { useFormDirty } from "@/shared/composables/useFormDirty";
import { firstErrorMessageFrom } from "@/shared/utils/ApiErrors";
import {
  type SavedFilter,
  getSavedFiltersQueryKey,
  useCreateSavedFilter,
  useUpdateSavedFilter,
} from "@/services/fyApi";

type Props = {
  path?: string;
  query?: string;
  savedFilter?: SavedFilter;
};

const props = withDefaults(defineProps<Props>(), {
  path: undefined,
  query: undefined,
  savedFilter: undefined,
});

const { t } = useI18n();
const { displayAlert, displaySuccess } = useAppNotifications();
const comlink = useComlink();
const queryClient = useQueryClient();

const initialValues = { name: props.savedFilter?.name ?? "" };

const { defineField, handleSubmit, values } = useForm({ initialValues });

useModalDirty(useFormDirty(values, initialValues));

const [name, nameProps] = defineField("name");

const createMutation = useCreateSavedFilter();
const updateMutation = useUpdateSavedFilter();

const submitting = computed(
  () => createMutation.isPending.value || updateMutation.isPending.value,
);

const onSubmit = handleSubmit(async (values) => {
  try {
    if (props.savedFilter) {
      await updateMutation.mutateAsync({
        id: props.savedFilter.id,
        data: { name: values.name },
      });
    } else {
      await createMutation.mutateAsync({
        data: {
          path: props.path ?? "",
          name: values.name,
          query: props.query ?? "",
        },
      });

      displaySuccess({
        text: t("filteredList.savedFilters.messages.saved", {
          name: values.name,
        }),
      });
    }

    await queryClient.invalidateQueries({
      queryKey: getSavedFiltersQueryKey(),
    });

    comlink.emit("close-modal", true);
  } catch (error) {
    displayAlert({
      text:
        firstErrorMessageFrom(error) ||
        t("filteredList.savedFilters.messages.saveFailed"),
    });
  }
});
</script>

<template>
  <Modal
    :title="
      savedFilter
        ? t('filteredList.savedFilters.rename')
        : t('filteredList.savedFilters.save')
    "
  >
    <form id="saved-filter-form" @submit.prevent="onSubmit">
      <FormInput
        v-model="name"
        v-bind="nameProps"
        name="name"
        rules="required|max:100"
        :label="t('filteredList.savedFilters.name')"
        no-placeholder
        autofocus
      />
    </form>

    <template #footer>
      <Btn
        :type="BtnTypesEnum.SUBMIT"
        form="saved-filter-form"
        :loading="submitting"
        data-test="saved-filter-submit"
      >
        {{ t("actions.save") }}
      </Btn>
    </template>
  </Modal>
</template>
