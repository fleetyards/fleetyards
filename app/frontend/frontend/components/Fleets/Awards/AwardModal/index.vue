<script lang="ts">
export default {
  name: "FleetAwardModal",
};
</script>

<script lang="ts" setup>
import { useForm } from "vee-validate";
import { VSwatches } from "vue3-swatches";
import Modal from "@/shared/components/AppModal/Inner/index.vue";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import FormTextarea from "@/shared/components/base/FormTextarea/index.vue";
import FormFileInput from "@/shared/components/base/FormFileInput/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import AwardMark from "@/frontend/components/Fleets/Awards/AwardMark/index.vue";
import { InputTypesEnum } from "@/shared/components/base/FormInput/types";
import { BtnTypesEnum } from "@/shared/components/base/Btn/types";
import { AllowedFileTypes } from "@/shared/components/DirectUpload/types";
import { useModalDirty } from "@/shared/components/AppModal/dirty";
import { useFormDirty } from "@/shared/composables/useFormDirty";
import { useI18n } from "@/shared/composables/useI18n";
import { useComlink } from "@/shared/composables/useComlink";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { validationErrorFrom } from "@/shared/utils/ApiErrors";
import {
  FleetAwardSymbolEnum,
  useCreateFleetAward,
  useUpdateFleetAward,
  type FleetAward,
  type FleetAwardKindEnum,
} from "@/services/fyApi";

type Props = {
  fleetSlug: string;
  award?: FleetAward;
  kind?: FleetAwardKindEnum;
  trackId?: string;
};

const props = withDefaults(defineProps<Props>(), {
  award: undefined,
  kind: "qualification",
  trackId: undefined,
});

type AwardForm = {
  name?: string;
  description?: string | null;
  color?: string | null;
  symbol?: FleetAwardSymbolEnum | null;
  icon?: string | null;
};

const { t } = useI18n();

const comlink = useComlink();

const { displaySuccess, displayAlert } = useAppNotifications();

const kind = computed(() => props.award?.kind ?? props.kind);

const initialValues: AwardForm = {
  name: props.award?.name,
  description: props.award?.description,
  color: props.award?.color,
  symbol: props.award?.symbol ?? null,
  icon: undefined,
};

const { defineField, handleSubmit, setErrors, values } = useForm<AwardForm>({
  initialValues,
});

useModalDirty(useFormDirty(values, initialValues));

const [name, nameProps] = defineField("name");
const [description, descriptionProps] = defineField("description");
const [color, colorProps] = defineField("color");
const [symbol] = defineField("symbol");
const [icon, iconProps] = defineField("icon");

const symbols = Object.values(FleetAwardSymbolEnum);

const preview = computed(() => ({
  kind: kind.value,
  symbol: symbol.value ?? null,
  color: color.value,
}));

const createMutation = useCreateFleetAward();

const updateMutation = useUpdateFleetAward();

const submitting = ref(false);

const formId = `fleet-award-${props.award?.id ?? "new"}`;

const onSubmit = handleSubmit(async (formValues) => {
  submitting.value = true;

  const data = {
    name: formValues.name ?? "",
    description: formValues.description || null,
    color: formValues.color || null,
    symbol: formValues.symbol ?? null,
    // `undefined` keeps an uploaded icon, `null` clears it.
    icon: formValues.icon,
  };

  const request = props.award
    ? updateMutation.mutateAsync({
        fleetSlug: props.fleetSlug,
        id: props.award.id,
        data,
      })
    : createMutation.mutateAsync({
        fleetSlug: props.fleetSlug,
        data: { ...data, kind: kind.value, trackId: props.trackId ?? null },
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
      award
        ? t('fleetAwards.headlines.edit', { name: award.name })
        : t(`fleetAwards.headlines.new.${kind}`)
    "
  >
    <form :id="formId" @submit.prevent="onSubmit">
      <FormInput
        v-model="name"
        v-bind="nameProps"
        name="name"
        rules="required|max:255"
        :label="t('fleetAwards.labels.name')"
        :autofocus="true"
      />
      <FormTextarea
        v-model="description"
        v-bind="descriptionProps"
        name="description"
        :label="t('fleetAwards.labels.description')"
        :maxlength="5000"
      />

      <fieldset class="award-symbols">
        <legend>{{ t("fleetAwards.labels.symbol") }}</legend>
        <div class="award-symbols__grid">
          <button
            v-for="key in symbols"
            :key="key"
            type="button"
            class="award-symbols__option"
            :class="{ 'award-symbols__option--active': symbol === key }"
            :aria-label="key"
            :aria-pressed="symbol === key"
            :data-test="`award-symbol-${key}`"
            @click="symbol = symbol === key ? null : key"
          >
            <AwardMark :award="{ kind, symbol: key, color }" />
          </button>
        </div>
      </fieldset>

      <div class="row">
        <div class="col-12 col-md-4">
          <FormFileInput
            v-model="icon"
            v-bind="iconProps"
            :file="award?.icon ?? undefined"
            name="icon"
            :label="t('fleetAwards.labels.icon')"
            :info="t('fleetAwards.labels.iconHint')"
            :allowed-types="AllowedFileTypes.IMAGE"
            clearable
            avatar
          />
        </div>
        <div class="col-12 col-md-8">
          <FormInput
            v-model="color"
            v-bind="colorProps"
            name="color"
            :type="InputTypesEnum.COLOR"
            :label="t('fleetAwards.labels.color')"
          />
          <VSwatches
            :model-value="color ?? undefined"
            :inline="true"
            @update:model-value="color = $event"
          />
        </div>
      </div>

      <div class="award-preview">
        <AwardMark :award="preview" />
        <span>{{ name || t(`fleetAwards.labels.kinds.${kind}`) }}</span>
      </div>
    </form>
    <template #footer>
      <Btn :type="BtnTypesEnum.SUBMIT" :form="formId" :loading="submitting">
        {{ t("actions.save") }}
      </Btn>
    </template>
  </Modal>
</template>

<style lang="scss" scoped>
.award-symbols {
  margin: 0 0 16px;
  padding: 0;
  border: 0;

  legend {
    margin-bottom: 8px;
    font-size: 0.9em;
  }
}

.award-symbols__grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(44px, 1fr));
  gap: 6px;
}

.award-symbols__option {
  display: grid;
  place-items: center;
  height: 44px;
  font-size: 1.3em;
  color: var(--color-text);
  background: transparent;
  border: 1px solid var(--color-edge-soft);
  border-radius: 6px;
  cursor: pointer;

  &:focus-visible {
    outline: 2px solid var(--color-primary);
    outline-offset: 2px;
  }
}

.award-symbols__option--active {
  border-color: var(--color-primary);
  background: color-mix(in srgb, var(--color-primary) 18%, transparent);
}

.award-preview {
  display: flex;
  align-items: center;
  gap: 10px;
  margin-top: 16px;
  font-size: 1.2em;
}
</style>
