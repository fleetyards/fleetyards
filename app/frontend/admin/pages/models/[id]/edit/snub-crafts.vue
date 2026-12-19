<script lang="ts">
export default {
  name: "AdminModelEditSnubCraftsPage",
};
</script>

<script lang="ts" setup>
import { useI18n } from "@/shared/composables/useI18n";
import Heading from "@/shared/components/base/Heading/index.vue";
import InlineEditableList from "@/shared/components/InlineEditableList/index.vue";

import {
  type ModelExtended,
  type ModelSnubCraft,
  type ModelSnubCraftInput,
  useListModelSnubCrafts as useListModelSnubCraftsQuery,
  useCreateModelSnubCraft as useCreateModelSnubCraftMutation,
  useUpdateModelSnubCraft as useUpdateModelSnubCraftMutation,
  useDestroyModelSnubCraft as useDestroyModelSnubCraftMutation,
  getListModelSnubCraftsQueryKey,
} from "@/services/fyAdminApi";
import { useQueryClient } from "@tanstack/vue-query";
import { usePagination } from "@/shared/composables/usePagination";
import Paginator from "@/shared/components/Paginator/index.vue";
import ModelSelect from "@/admin/components/base/ModelSelect/index.vue";
import ModelModuleSelect from "@/admin/components/base/ModelModuleSelect/index.vue";

type Props = {
  model: ModelExtended;
};

const props = defineProps<Props>();

const { t } = useI18n();
const queryClient = useQueryClient();

const editableList = ref<{
  editingId: string | null;
  creating: boolean;
  startCreate: () => void;
  finishEdit: () => void;
  finishCreate: () => void;
} | null>(null);

const snubCraftsQueryParams = computed(() => ({
  page: page.value,
  perPage: perPage.value,
  q: {
    modelIdEq: props.model.id,
  },
}));

const { perPage, page, updatePerPage } = usePagination();

const { data, isLoading } = useListModelSnubCraftsQuery(snubCraftsQueryParams);

const invalidateSnubCrafts = () =>
  queryClient.invalidateQueries({
    queryKey: getListModelSnubCraftsQueryKey(),
  });

// A module belongs to the craft it was picked for.
const pickSnubCraft = (form: ModelSnubCraftInput, snubCraftId?: string) => {
  if (form.snubCraftId === snubCraftId) return;

  form.snubCraftId = snubCraftId;
  form.modelModuleId = null;
};

const withModule = (form: ModelSnubCraftInput) => ({
  ...form,
  modelModuleId: form.modelModuleId ?? null,
});

// Edit
const editForm = ref<ModelSnubCraftInput>({});

const onStartEdit = (record: ModelSnubCraft) => {
  editForm.value = {
    snubCraftId: record.snubCraftId,
    modelModuleId: record.modelModuleId,
  };
};

const updateMutation = useUpdateModelSnubCraftMutation({
  mutation: {
    onSettled: invalidateSnubCrafts,
  },
});

const onSaveEdit = async () => {
  const id = editableList.value?.editingId;
  if (!id) return;

  await updateMutation.mutateAsync({
    id,
    data: withModule(editForm.value),
  });

  editableList.value?.finishEdit();
};

// Delete
const destroyMutation = useDestroyModelSnubCraftMutation({
  mutation: {
    onSettled: invalidateSnubCrafts,
  },
});

const onDestroy = async (record: ModelSnubCraft) => {
  await destroyMutation.mutateAsync({ id: record.id });
};

// Create
const createForm = ref<ModelSnubCraftInput>({
  modelId: props.model.id,
});

const onStartCreate = () => {
  createForm.value = {
    modelId: props.model.id,
  };
};

const createMutation = useCreateModelSnubCraftMutation({
  mutation: {
    onSettled: invalidateSnubCrafts,
  },
});

const onSaveCreate = async () => {
  await createMutation.mutateAsync({
    data: withModule(createForm.value),
  });

  editableList.value?.finishCreate();
};
</script>

<template>
  <div class="flex items-center justify-between mb-4">
    <Heading hero>{{ t("headlines.admin.models.edit.snubCrafts") }}</Heading>
    <Btn
      :disabled="editableList?.creating"
      @click="editableList?.startCreate()"
    >
      <i class="fa-duotone fa-plus" />
      {{ t("actions.add") }}
    </Btn>
  </div>

  <InlineEditableList
    empty-name="Snub Crafts"
    :loading="isLoading"
    ref="editableList"
    :items="(data?.items as ModelSnubCraft[]) || []"
    :confirm-destroy-text="t('messages.confirm.modelSnubCraft.destroy')"
    @start-edit="onStartEdit"
    @save-edit="onSaveEdit"
    @start-create="onStartCreate"
    @save-create="onSaveCreate"
    @destroy="onDestroy"
  >
    <template #display="{ item }">
      <span v-if="item.snubCraft">{{ item.snubCraft.name }}</span>
      <span v-if="item.modelModule" class="text-muted">
        {{ item.modelModule.name }}
      </span>
    </template>

    <template #headline="{ item }">
      {{ item.snubCraft?.name }}
    </template>

    <template #edit>
      <ModelSelect
        :model-value="editForm.snubCraftId"
        value-attr="id"
        no-label
        inline
        translation-key="modelSnubCraft.snubCraft"
        :multiple="false"
        name="edit-snub-craft-model"
        @update:model-value="pickSnubCraft(editForm, $event)"
      />
      <ModelModuleSelect
        v-model="editForm.modelModuleId"
        :model-id="editForm.snubCraftId"
        translation-key="modelSnubCraft.modelModule"
        name="edit-snub-craft-module"
      />
    </template>

    <template #create>
      <ModelSelect
        :model-value="createForm.snubCraftId"
        value-attr="id"
        no-label
        inline
        translation-key="modelSnubCraft.snubCraft"
        :multiple="false"
        name="create-snub-craft-model"
        @update:model-value="pickSnubCraft(createForm, $event)"
      />
      <ModelModuleSelect
        v-model="createForm.modelModuleId"
        :model-id="createForm.snubCraftId"
        translation-key="modelSnubCraft.modelModule"
        name="create-snub-craft-module"
      />
    </template>
  </InlineEditableList>

  <Paginator
    :query-result-ref="data"
    :per-page="perPage"
    :update-per-page="updatePerPage"
  />
</template>
