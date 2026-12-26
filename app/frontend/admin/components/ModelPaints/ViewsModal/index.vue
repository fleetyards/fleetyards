<script lang="ts">
export default {
  name: "ModelPaintViewsModal",
};
</script>

<script lang="ts" setup>
import Modal from "@/shared/components/AppModal/Inner/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import Heading from "@/shared/components/base/Heading/index.vue";
import FormFileInput from "@/shared/components/base/FormFileInput/index.vue";
import {
  BtnSizesEnum,
  BtnTypesEnum,
  BtnVariantsEnum,
} from "@/shared/components/base/Btn/types";
import { AllowedFileTypes } from "@/shared/components/DirectUpload/types";
import {
  type ViewField,
  FIELD_SECTIONS,
} from "@/admin/components/Models/ViewsFolderUpload/mapping";
import {
  type ModelPaint,
  type ModelPaintInput,
  useUpdateModelPaint as useUpdateModelPaintMutation,
  getListModelPaintsQueryKey,
} from "@/services/fyAdminApi";
import { useI18n } from "@/shared/composables/useI18n";
import { useComlink } from "@/shared/composables/useComlink";
import { useModalDirty } from "@/shared/components/AppModal/dirty";
import { useQueryClient } from "@tanstack/vue-query";

type Props = {
  paint: ModelPaint;
};

const props = defineProps<Props>();

const { t } = useI18n();
const comlink = useComlink();
const queryClient = useQueryClient();

// A field left untouched is not sent, so it keeps what the import attached.
const values = ref<Partial<Record<ViewField, string | null>>>({});

useModalDirty(() => Object.keys(values.value).length > 0);

const updateMutation = useUpdateModelPaintMutation();

const submit = async () => {
  await updateMutation.mutateAsync({
    id: props.paint.id,
    data: values.value as ModelPaintInput,
  });

  await queryClient.invalidateQueries({
    queryKey: getListModelPaintsQueryKey(),
  });

  comlink.emit("close-modal", true);
};
</script>

<template>
  <Modal :title="t('headlines.admin.modelPaints.views')" :eyebrow="paint.name">
    <form id="model-paint-views" @submit.prevent="submit">
      <section
        v-for="section in FIELD_SECTIONS"
        :key="section.state"
        class="paint-views-section"
      >
        <Heading level="h2" size="lg">
          {{ t(`labels.model.state.${section.state}`) }}
        </Heading>

        <div v-for="(row, index) in section.views" :key="index" class="row">
          <div
            v-for="field in row"
            :key="field"
            class="col-12 col-sm-6 col-md-3"
          >
            <FormFileInput
              v-model="values[field]"
              :file="paint.media?.[field]"
              :translation-key="`model.${field}`"
              :allowed-types="AllowedFileTypes.IMAGE"
              :name="`paint-${field}`"
              transparent
              clearable
            />
          </div>
        </div>
      </section>
    </form>

    <template #footer>
      <Btn
        :variant="BtnVariantsEnum.BARE"
        :size="BtnSizesEnum.LG"
        @click="comlink.emit('close-modal')"
      >
        {{ t("actions.cancel") }}
      </Btn>
      <Btn
        :type="BtnTypesEnum.SUBMIT"
        :size="BtnSizesEnum.LG"
        form="model-paint-views"
        :loading="updateMutation.isPending.value"
      >
        {{ t("actions.save") }}
      </Btn>
    </template>
  </Modal>
</template>

<style lang="scss" scoped>
.paint-views-section + .paint-views-section {
  margin-top: 2.5rem;
}
</style>
