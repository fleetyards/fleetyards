<script lang="ts">
export default {
  name: "SquadJoinForm",
};
</script>

<script lang="ts" setup>
import Btn from "@/shared/components/base/Btn/index.vue";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import FormInputGroup from "@/shared/components/base/FormInputGroup/index.vue";
import { BtnTypesEnum } from "@/shared/components/base/Btn/types";
import { useI18n } from "@/shared/composables/useI18n";

type Props = {
  loading?: boolean;
};

withDefaults(defineProps<Props>(), {
  loading: false,
});

const emit = defineEmits<{
  join: [code: string];
}>();

const { t } = useI18n();

const code = ref<string | null>(null);

// Codes leave out 0, 1, I, L and O, so whatever was typed is only tidied up;
// the server decides whether it names a squad.
const normalized = computed(() =>
  (code.value ?? "").replace(/[\s-]/g, "").toUpperCase(),
);

const submit = () => {
  if (normalized.value) emit("join", normalized.value);
};
</script>

<template>
  <form class="squad-join" data-test="squad-join" @submit.prevent="submit">
    <FormInputGroup inline>
      <FormInput
        v-model="code"
        name="squadJoinCode"
        :label="t('squad.join.label')"
        :placeholder="t('squad.join.placeholder')"
        autocomplete="off"
        no-label
      />
      <Btn
        :type="BtnTypesEnum.SUBMIT"
        :loading="loading"
        :disabled="!normalized"
        data-test="squad-join-submit"
      >
        {{ t("squad.join.submit") }}
      </Btn>
    </FormInputGroup>
  </form>
</template>
