<script lang="ts">
export default {
  name: "AdminApiTokensSecret",
};
</script>

<script lang="ts" setup>
import Alert from "@/shared/components/base/Alert/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import { BtnSizesEnum } from "@/shared/components/base/Btn/types";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { useI18n } from "@/shared/composables/useI18n";

type Props = {
  secret: string;
};

const props = defineProps<Props>();

const emit = defineEmits<{ dismiss: [] }>();

const { t } = useI18n();
const { displaySuccess, displayAlert } = useAppNotifications();

const copy = async () => {
  try {
    await navigator.clipboard.writeText(props.secret);
    displaySuccess({ text: t("messages.admin.apiTokens.copied") });
  } catch {
    displayAlert({ text: t("messages.admin.apiTokens.copyFailed") });
  }
};
</script>

<template>
  <Alert
    variant="success"
    :title="t('labels.admin.apiTokens.secret')"
    icon="fa-duotone fa-key"
  >
    <p class="api-token-secret-warning">
      {{ t("messages.admin.apiTokens.secretWarning") }}
    </p>
    <div class="api-token-secret">
      <input
        type="text"
        readonly
        :value="secret"
        class="api-token-secret-field"
        :aria-label="t('labels.admin.apiTokens.secret')"
        @focus="($event.target as HTMLInputElement).select()"
      />
      <Btn :size="BtnSizesEnum.SM" @click="copy">
        <i class="fa-light fa-copy" />
        <span>{{ t("actions.copy") }}</span>
      </Btn>
      <Btn :size="BtnSizesEnum.SM" @click="emit('dismiss')">
        {{ t("actions.done") }}
      </Btn>
    </div>
  </Alert>
</template>

<style lang="scss" scoped>
.api-token-secret-warning {
  margin: 0 0 10px;
}

.api-token-secret {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
  align-items: center;
}

.api-token-secret-field {
  flex: 1 1 320px;
  min-width: 0;
  font-family: monospace;
}
</style>
