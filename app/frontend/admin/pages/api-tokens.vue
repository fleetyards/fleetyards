<script lang="ts">
export default {
  name: "AdminApiTokensPage",
};
</script>

<script lang="ts" setup>
import { type AdminApiTokenCreated, useApiTokens } from "@/services/fyAdminApi";
import Heading from "@/shared/components/base/Heading/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import { BtnSizesEnum } from "@/shared/components/base/Btn/types";
import AdminApiTokensForm from "@/admin/components/ApiTokens/Form/index.vue";
import AdminApiTokensSecret from "@/admin/components/ApiTokens/Secret/index.vue";
import AdminApiTokensList from "@/admin/components/ApiTokens/List/index.vue";
import { useI18n } from "@/shared/composables/useI18n";

const { t } = useI18n();

const { data: tokens, isLoading } = useApiTokens();

const creating = ref(false);

// Held only in memory: once dismissed or navigated away from, it is gone.
const secret = ref<string | undefined>();

const onCreated = (result: AdminApiTokenCreated) => {
  secret.value = result.secret;
  creating.value = false;
};
</script>

<template>
  <Heading hero>{{ t("headlines.admin.apiTokens.index") }}</Heading>
  <p class="api-tokens-intro">
    {{ t("messages.admin.apiTokens.intro") }}
  </p>

  <Teleport to="#header-right">
    <Btn
      v-if="!creating"
      class="navigation-header-pinned"
      :size="BtnSizesEnum.MD"
      :aria-label="t('actions.create')"
      mobile-icon-only
      @click="creating = true"
    >
      <i class="fa fa-plus" />
      {{ t("actions.create") }}
    </Btn>
  </Teleport>

  <AdminApiTokensSecret
    v-if="secret"
    :secret="secret"
    class="api-tokens-section"
    @dismiss="secret = undefined"
  />

  <section v-if="creating" class="api-tokens-section">
    <Heading>{{ t("headlines.admin.apiTokens.new") }}</Heading>
    <AdminApiTokensForm @created="onCreated" @cancel="creating = false" />
  </section>

  <AdminApiTokensList :tokens="tokens || []" :loading="isLoading" />
</template>

<style lang="scss" scoped>
.api-tokens-intro {
  max-width: 720px;
}

.api-tokens-section {
  margin-bottom: 24px;
}
</style>
