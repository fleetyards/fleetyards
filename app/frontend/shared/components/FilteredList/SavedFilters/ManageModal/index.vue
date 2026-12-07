<script lang="ts">
export default {
  name: "FilteredListSavedFiltersManageModal",
};
</script>

<script lang="ts" setup>
import { useQueryClient } from "@tanstack/vue-query";
import Modal from "@/shared/components/AppModal/Inner/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import BtnConfirm from "@/shared/components/base/BtnConfirm/index.vue";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import FormInputGroup from "@/shared/components/base/FormInputGroup/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { firstErrorMessageFrom } from "@/shared/utils/ApiErrors";
import {
  type SavedFilter,
  getSavedFiltersQueryKey,
  useDestroySavedFilter,
  useSavedFilters,
  useUpdateSavedFilter,
} from "@/services/fyApi";

interface Props {
  path: string;
}

const props = defineProps<Props>();

const { t } = useI18n();
const { displayAlert } = useAppNotifications();
const queryClient = useQueryClient();

const { data: savedFilters } = useSavedFilters(() => ({ path: props.path }));

const refresh = () =>
  queryClient.invalidateQueries({ queryKey: getSavedFiltersQueryKey() });

const failureWith = (fallback: () => string) => (error: unknown) => {
  displayAlert({ text: firstErrorMessageFrom(error) || fallback() });
};

const updateMutation = useUpdateSavedFilter({
  mutation: {
    onSuccess: refresh,
    onError: failureWith(() =>
      t("filteredList.savedFilters.messages.saveFailed"),
    ),
  },
});
const destroyMutation = useDestroySavedFilter({
  mutation: {
    onSuccess: refresh,
    onError: failureWith(() =>
      t("filteredList.savedFilters.messages.deleteFailed"),
    ),
  },
});

const editingId = ref<string>();
const editingName = ref("");

const startRename = (savedFilter: SavedFilter) => {
  editingId.value = savedFilter.id;
  editingName.value = savedFilter.name;
};

const rename = (savedFilter: SavedFilter) => {
  const name = editingName.value.trim();

  if (!name || name === savedFilter.name) {
    editingId.value = undefined;

    return;
  }

  updateMutation.mutate(
    { id: savedFilter.id, data: { name } },
    {
      onSuccess: () => {
        editingId.value = undefined;
      },
    },
  );
};

const destroy = (savedFilter: SavedFilter) => {
  destroyMutation.mutate({ id: savedFilter.id });
};
</script>

<template>
  <Modal :title="t('filteredList.savedFilters.manage')">
    <ul v-if="savedFilters?.length" class="saved-filters-manage">
      <li
        v-for="savedFilter in savedFilters"
        :key="savedFilter.id"
        class="saved-filters-manage__row"
        data-test="saved-filters-manage-row"
      >
        <form
          v-if="editingId === savedFilter.id"
          class="saved-filters-manage__name"
          @submit.prevent="rename(savedFilter)"
        >
          <FormInputGroup inline>
            <FormInput
              v-model="editingName"
              :name="`saved-filter-name-${savedFilter.id}`"
              :label="t('filteredList.savedFilters.name')"
              no-label
              autofocus
            />
            <Btn
              type="submit"
              :loading="updateMutation.isPending.value"
              data-test="saved-filters-manage-rename-submit"
            >
              {{ t("actions.save") }}
            </Btn>
          </FormInputGroup>
        </form>
        <template v-else>
          <span class="saved-filters-manage__name">
            {{ savedFilter.name }}
          </span>
          <Btn
            v-tooltip="t('filteredList.savedFilters.rename')"
            :aria-label="t('filteredList.savedFilters.rename')"
            data-test="saved-filters-manage-rename"
            @click="startRename(savedFilter)"
          >
            <i class="fa-light fa-pen" />
          </Btn>
          <BtnConfirm
            :question="t('filteredList.savedFilters.confirmDelete')"
            data-test="saved-filters-manage-delete"
            @confirm="destroy(savedFilter)"
          >
            <i class="fa-light fa-trash" />
          </BtnConfirm>
        </template>
      </li>
    </ul>
    <p v-else class="saved-filters-manage__empty">
      {{ t("filteredList.savedFilters.empty") }}
    </p>
  </Modal>
</template>

<style lang="scss" scoped>
.saved-filters-manage {
  display: flex;
  flex-direction: column;
  gap: 8px;
  padding: 0;
  margin: 0;
  list-style: none;
}

.saved-filters-manage__row {
  display: flex;
  align-items: center;
  gap: 8px;
}

.saved-filters-manage__name {
  flex: 1;
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

form.saved-filters-manage__name {
  overflow: visible;
}

.saved-filters-manage__empty {
  margin: 0;
}
</style>
