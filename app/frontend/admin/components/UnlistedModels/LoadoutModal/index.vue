<script lang="ts">
export default {
  name: "UnlistedModelLoadoutModal",
};
</script>

<script lang="ts" setup>
import Modal from "@/shared/components/AppModal/Inner/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import { BtnTypesEnum } from "@/shared/components/base/Btn/types";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import ModelSelect from "@/admin/components/base/ModelSelect/index.vue";
import {
  type ScDataUnlistedModel,
  useScDataUnlistedModelMarkAsLoadout,
  getScDataUnlistedModelsQueryKey,
} from "@/services/fyAdminApi";
import { useI18n } from "@/shared/composables/useI18n";
import { useComlink } from "@/shared/composables/useComlink";
import { useModalDirty } from "@/shared/components/AppModal/dirty";
import { useQueryClient } from "@tanstack/vue-query";

type Props = {
  unlistedModel: ScDataUnlistedModel;
};

const props = defineProps<Props>();

const { t } = useI18n();
const comlink = useComlink();
const queryClient = useQueryClient();

const modelId = ref<string | undefined>(props.unlistedModel.baseModel?.id);

// A game name leads with the ship: "Gladius Dunlevy" is the Gladius' "Dunlevy".
const suggestedName = () => {
  const { suggestedName: name, baseModel } = props.unlistedModel;

  return baseModel?.name && name.startsWith(`${baseModel.name} `)
    ? name.slice(baseModel.name.length + 1)
    : name;
};

const name = ref<string | undefined>(suggestedName());
const complete = computed(() => !!modelId.value && !!name.value?.trim());
const submitting = ref(false);
const error = ref<string | undefined>();

const initial = { modelId: modelId.value, name: name.value };

useModalDirty(
  () => modelId.value !== initial.modelId || name.value !== initial.name,
);

const loadoutMutation = useScDataUnlistedModelMarkAsLoadout();

const submit = async () => {
  if (!modelId.value || !name.value?.trim() || submitting.value) return;

  submitting.value = true;
  error.value = undefined;

  try {
    await loadoutMutation.mutateAsync({
      id: props.unlistedModel.id,
      data: { modelId: modelId.value, name: name.value.trim() },
    });

    await queryClient.invalidateQueries({
      queryKey: getScDataUnlistedModelsQueryKey(),
    });

    comlink.emit("close-modal", true);
  } catch (err) {
    error.value = err instanceof Error ? err.message : String(err);
  } finally {
    submitting.value = false;
  }
};
</script>

<template>
  <Modal :title="t('headlines.admin.unlistedModels.loadout')">
    <p class="hint">
      <i class="fa-light fa-info-circle" />
      {{
        t("labels.unlistedModel.loadoutHint", {
          identifier: props.unlistedModel.identifier,
        })
      }}
    </p>

    <form id="unlisted-model-loadout" @submit.prevent="submit">
      <ModelSelect
        v-model="modelId"
        :no-label="false"
        value-attr="id"
        :multiple="false"
        name="model"
      />

      <FormInput
        v-model="name"
        name="loadoutName"
        :label="t('labels.unlistedModel.loadoutName')"
      />

      <p v-if="error" class="text-danger">{{ error }}</p>
    </form>

    <template #footer>
      <Btn
        :type="BtnTypesEnum.SUBMIT"
        form="unlisted-model-loadout"
        :loading="submitting"
        :disabled="!complete || submitting"
      >
        {{ t("actions.unlistedModel.markAsLoadout") }}
      </Btn>
    </template>
  </Modal>
</template>
