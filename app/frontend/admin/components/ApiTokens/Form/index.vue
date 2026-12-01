<script lang="ts">
export default {
  name: "AdminApiTokensForm",
};
</script>

<script lang="ts" setup>
import { useForm } from "vee-validate";
import { useQueryClient } from "@tanstack/vue-query";
import {
  type AdminApiTokenCreated,
  type AdminApiTokenAccessLevelEnum,
  AdminApiTokenResourceAccessEnum,
  type AdminUserResourceAccessEnum,
  type NullableAdminApiTokenLifetimeEnum,
  getApiTokensQueryKey,
  useCreateApiToken,
} from "@/services/fyAdminApi";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import RadioList from "@/shared/components/base/RadioList/index.vue";
import FormActions from "@/shared/components/base/FormActions/index.vue";
import Alert from "@/shared/components/base/Alert/index.vue";
import { AlertSizesEnum } from "@/shared/components/base/Alert/types";
import AdminUserResourceAccess from "@/admin/components/AdminUsers/ResourceAccess/index.vue";
import { useFormFeedback } from "@/admin/composables/useFormFeedback";
import { useSessionStore } from "@/admin/stores/session";
import { useI18n } from "@/shared/composables/useI18n";
import { validationErrorFrom } from "@/shared/utils/ApiErrors";

const emit = defineEmits<{
  created: [result: AdminApiTokenCreated];
  cancel: [];
}>();

const LIFETIMES = ["7", "30", "90", "365"] as const;
const NO_EXPIRY = "none";

const { t } = useI18n();
const queryClient = useQueryClient();
const sessionStore = useSessionStore();
const { failed } = useFormFeedback();

// Only privileges a token can use; a super admin may pick any of those,
// everyone else only the ones they hold.
const tokenPrivileges = Object.values(
  AdminApiTokenResourceAccessEnum,
) as AdminUserResourceAccessEnum[];

const available = computed(() =>
  sessionStore.isSuperAdmin
    ? tokenPrivileges
    : tokenPrivileges.filter((privilege) =>
        (sessionStore.resourceAccess as string[]).includes(privilege),
      ),
);

const { defineField, handleSubmit, meta, setErrors } = useForm<{
  name: string;
}>({
  initialValues: { name: "" },
  validationSchema: { name: "required|max:100" },
});

const [name, nameProps] = defineField("name");

// Kept outside the form: a vee-validate array field counts picks but never
// marks the checkbox rows, and the radio groups only mirror into it.
const resourceAccess = ref<AdminUserResourceAccessEnum[]>([]);
const accessLevel = ref<string>("read");
const lifetime = ref<string>("90");

const accessLevelOptions = computed(() => [
  { value: "read", label: t("labels.admin.apiTokens.accessLevels.read") },
  {
    value: "read_write",
    label: t("labels.admin.apiTokens.accessLevels.readWrite"),
  },
]);

const lifetimeOptions = computed(() => [
  ...LIFETIMES.map((days) => ({
    value: days,
    label: t("labels.admin.apiTokens.lifetimes.days", { count: Number(days) }),
  })),
  { value: NO_EXPIRY, label: t("labels.admin.apiTokens.lifetimes.never") },
]);

const createMutation = useCreateApiToken();

const submitting = computed(() => createMutation.isPending.value);

const resourcesMissing = ref(false);

// Refusals the server reports for fields vee-validate does not hold.
const resourceError = ref<string | undefined>();
const lifetimeError = ref<string | undefined>();

watch(resourceAccess, () => {
  resourcesMissing.value = false;
  resourceError.value = undefined;
});

watch(lifetime, () => {
  lifetimeError.value = undefined;
});

const onSubmit = handleSubmit(async (values) => {
  if (resourceAccess.value.length === 0) {
    resourcesMissing.value = true;
    return;
  }

  await createMutation
    .mutateAsync({
      data: {
        name: values.name,
        resourceAccess:
          resourceAccess.value as AdminApiTokenResourceAccessEnum[],
        accessLevel: accessLevel.value as AdminApiTokenAccessLevelEnum,
        expiresInDays:
          lifetime.value === NO_EXPIRY
            ? null
            : (Number(lifetime.value) as NullableAdminApiTokenLifetimeEnum),
      },
    })
    .then((result) => {
      void queryClient.invalidateQueries({ queryKey: getApiTokensQueryKey() });
      emit("created", result);
    })
    .catch((error) => {
      const { formErrors } = validationErrorFrom(error);
      resourceError.value = formErrors.resourceAccess?.join(" ");
      lifetimeError.value = formErrors.expiresAt?.join(" ");
      failed(error, setErrors);
    });
});
</script>

<template>
  <form id="admin-api-token-form" @submit.prevent="onSubmit">
    <FormInput
      v-model="name"
      v-bind="nameProps"
      name="name"
      translation-key="admin.apiTokens.name"
    />
    <div class="row">
      <div class="col-12 col-md-6">
        <RadioList
          v-model="accessLevel"
          name="accessLevel"
          :label="t('labels.admin.apiTokens.accessLevel')"
          :options="accessLevelOptions"
        />
      </div>
      <div class="col-12 col-md-6">
        <RadioList
          v-model="lifetime"
          name="lifetime"
          :label="t('labels.admin.apiTokens.lifetime')"
          :options="lifetimeOptions"
          inline
        />
        <p v-if="lifetimeError" class="text-danger api-token-form-error">
          {{ lifetimeError }}
        </p>
      </div>
    </div>
    <Alert
      v-if="lifetime === NO_EXPIRY"
      variant="warning"
      :size="AlertSizesEnum.COMPACT"
    >
      {{ t("messages.admin.apiTokens.noExpiryWarning") }}
    </Alert>
    <AdminUserResourceAccess v-model="resourceAccess" :available="available" />
    <p v-if="resourcesMissing" class="text-danger api-token-form-error">
      {{ t("messages.admin.apiTokens.resourcesRequired") }}
    </p>
    <p v-else-if="resourceError" class="text-danger api-token-form-error">
      {{ resourceError }}
    </p>
    <FormActions
      :submitting="submitting"
      form-id="admin-api-token-form"
      :dirty="meta.dirty || resourceAccess.length > 0"
      @cancel="emit('cancel')"
    />
  </form>
</template>

<style lang="scss" scoped>
.api-token-form-error {
  margin: 8px 0 0;
}
</style>
