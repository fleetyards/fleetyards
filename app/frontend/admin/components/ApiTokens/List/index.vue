<script lang="ts">
export default {
  name: "AdminApiTokensList",
};
</script>

<script lang="ts" setup>
import { useQueryClient } from "@tanstack/vue-query";
import {
  type AdminApiToken,
  getAdminUserApiTokensQueryKey,
  getApiTokensQueryKey,
  useRevokeApiToken,
} from "@/services/fyAdminApi";
import BaseTable from "@/shared/components/base/Table/index.vue";
import { type BaseTableCol } from "@/shared/components/base/Table/types";
import BtnConfirm from "@/shared/components/base/BtnConfirm/index.vue";
import { BtnSizesEnum } from "@/shared/components/base/Btn/types";
import Pill from "@/shared/components/base/Pill/index.vue";
import { PillVariantsEnum } from "@/shared/components/base/Pill/types";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { useFormFeedback } from "@/admin/composables/useFormFeedback";
import { useI18n } from "@/shared/composables/useI18n";

type Props = {
  tokens: AdminApiToken[];
  loading?: boolean;
  // Set when the list shows another admin's tokens, so revoking refreshes it.
  adminUserId?: string;
};

const props = withDefaults(defineProps<Props>(), {
  loading: false,
  adminUserId: undefined,
});

const { t, l } = useI18n();
const queryClient = useQueryClient();
const { displaySuccess } = useAppNotifications();
const { failed } = useFormFeedback();

const columns = computed<BaseTableCol<AdminApiToken>[]>(() => [
  { name: "name", label: t("labels.admin.apiTokens.name") },
  {
    name: "tokenPrefix",
    label: t("labels.admin.apiTokens.prefix"),
    mobile: false,
  },
  {
    name: "resourceAccess",
    label: t("labels.admin.apiTokens.resources"),
    mobile: false,
  },
  { name: "accessLevel", label: t("labels.admin.apiTokens.accessLevel") },
  {
    name: "expiresAt",
    label: t("labels.admin.apiTokens.expiresAt"),
    mobile: false,
  },
  {
    name: "lastUsedAt",
    label: t("labels.admin.apiTokens.lastUsed"),
    mobile: false,
  },
  { name: "status", label: t("labels.admin.apiTokens.status") },
]);

const status = (token: AdminApiToken) => {
  if (token.revoked) {
    return { key: "revoked", variant: PillVariantsEnum.NEUTRAL };
  }
  if (token.expired) {
    return { key: "expired", variant: PillVariantsEnum.WARNING };
  }
  return { key: "active", variant: PillVariantsEnum.SUCCESS };
};

const revokeMutation = useRevokeApiToken();

const revoke = async (token: AdminApiToken) => {
  try {
    await revokeMutation.mutateAsync({ id: token.id });
  } catch (error) {
    // The token is still live: saying nothing would read as revoked.
    failed(error);
    return;
  }

  displaySuccess({ text: t("messages.admin.apiTokens.revoked") });

  void queryClient.invalidateQueries({ queryKey: getApiTokensQueryKey() });
  if (props.adminUserId) {
    void queryClient.invalidateQueries({
      queryKey: getAdminUserApiTokensQueryKey(props.adminUserId),
    });
  }
};
</script>

<template>
  <BaseTable
    :records="tokens"
    primary-key="id"
    :columns="columns"
    :loading="loading"
    :empty-visible="!loading && tokens.length === 0"
  >
    <template #col-name="{ record }">
      {{ record.name }}
    </template>
    <template #col-tokenPrefix="{ record }">
      <code>{{ record.tokenPrefix }}…</code>
    </template>
    <template #col-resourceAccess="{ record }">
      {{
        record.resourceAccess
          .map((privilege) =>
            t(`labels.admin.resourceAccess.privileges.${privilege}`),
          )
          .join(", ")
      }}
    </template>
    <template #col-accessLevel="{ record }">
      {{
        record.accessLevel === "read_write"
          ? t("labels.admin.apiTokens.accessLevels.readWrite")
          : t("labels.admin.apiTokens.accessLevels.read")
      }}
    </template>
    <template #col-expiresAt="{ record }">
      {{
        record.expiresAt
          ? l(record.expiresAt, "datetime.formats.short")
          : t("labels.admin.apiTokens.lifetimes.never")
      }}
    </template>
    <template #col-lastUsedAt="{ record }">
      <template v-if="record.lastUsedAt">
        {{ l(record.lastUsedAt, "datetime.formats.short") }}
        <span v-if="record.lastUsedIp" class="text-muted">
          · {{ record.lastUsedIp }}
        </span>
      </template>
      <span v-else class="text-muted">
        {{ t("labels.admin.apiTokens.notUsed") }}
      </span>
    </template>
    <template #col-status="{ record }">
      <Pill :variant="status(record).variant">
        {{ t(`labels.admin.apiTokens.statuses.${status(record).key}`) }}
      </Pill>
    </template>
    <template #actions="{ record }">
      <BtnConfirm
        v-if="!record.revoked"
        :size="BtnSizesEnum.SM"
        :question="t('messages.admin.apiTokens.revokeQuestion')"
        hide-question
        :disabled="revokeMutation.isPending.value"
        @confirm="revoke(record)"
      >
        {{ t("actions.revoke") }}
      </BtnConfirm>
    </template>
  </BaseTable>
</template>
