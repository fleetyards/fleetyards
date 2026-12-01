<script lang="ts">
export default {
  name: "AdminAdminUserEditPage",
};
</script>

<script lang="ts" setup>
import { useI18n } from "@/shared/composables/useI18n";
import Heading from "@/shared/components/base/Heading/index.vue";
import {
  type AdminUser,
  type AdminUserInput,
  useUpdateAdminUser,
  getAdminUsersQueryKey,
  getAdminUserQueryKey,
} from "@/services/fyAdminApi";
import { useForm } from "vee-validate";
import { useFormFeedback } from "@/admin/composables/useFormFeedback";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import FormToggle from "@/shared/components/base/FormToggle/index.vue";
import FormActions from "@/shared/components/base/FormActions/index.vue";
import AdminUserResourceAccess from "@/admin/components/AdminUsers/ResourceAccess/index.vue";
import { useBreadCrumbs } from "@/shared/composables/useBreadCrumbs";
import { useQueryClient } from "@tanstack/vue-query";
import { useAdminUserApiTokens } from "@/services/fyAdminApi";
import AdminApiTokensList from "@/admin/components/ApiTokens/List/index.vue";
import { useSessionStore } from "@/admin/stores/session";

type Props = {
  adminUser: AdminUser;
};

const props = defineProps<Props>();

const { t } = useI18n();

const sessionStore = useSessionStore();

// Super admins see an admin's tokens here, to revoke them when someone leaves
// or a token leaks.
const { data: apiTokens, isLoading: apiTokensLoading } = useAdminUserApiTokens(
  () => props.adminUser.id ?? "",
  {
    query: {
      enabled: computed(
        () => sessionStore.isSuperAdmin && !!props.adminUser.id,
      ),
    },
  },
);
const router = useRouter();
const { extend } = useBreadCrumbs();
const queryClient = useQueryClient();

const initialValues = ref<AdminUserInput>({
  username: props.adminUser.username,
  email: props.adminUser.email,
  superAdmin: props.adminUser.superAdmin,
  resourceAccess: props.adminUser.resourceAccess,
});

const validationSchema = {
  username: "required",
  email: "required",
};

const { defineField, handleSubmit, meta, setErrors } = useForm<AdminUserInput>({
  initialValues: initialValues.value,
  validationSchema,
});

const [username, usernameProps] = defineField("username");
const [email, emailProps] = defineField("email");
const [password, passwordProps] = defineField("password");
const [passwordConfirmation, passwordConfirmationProps] = defineField(
  "passwordConfirmation",
);
const [superAdmin, superAdminProps] = defineField("superAdmin");
const [resourceAccess] = defineField("resourceAccess");

const submitting = ref(false);

const updateMutation = useUpdateAdminUser({
  mutation: {
    onSettled: () => {
      const promises: Promise<void>[] = [
        queryClient.invalidateQueries({
          queryKey: getAdminUsersQueryKey(),
        }),
      ];
      if (props.adminUser.id) {
        promises.push(
          queryClient.invalidateQueries({
            queryKey: getAdminUserQueryKey(props.adminUser.id),
          }),
        );
      }
      void Promise.all(promises);
    },
  },
});

const { updated, failed } = useFormFeedback();

const onSubmit = handleSubmit(async (values) => {
  submitting.value = true;

  await updateMutation
    .mutateAsync({ id: props.adminUser.id!, data: values })
    .then(updated)
    .catch((error) => {
      failed(error, setErrors);
    })
    .finally(() => {
      submitting.value = false;
    });
});

const handleCancel = async () => {
  await router.push(
    extend({
      name: "admin-admins",
      hash: `#${props.adminUser.id}`,
    }),
  );
};
</script>

<template>
  <Heading hero>{{ t("headlines.admin.admins.edit") }}</Heading>
  <form id="admin-admin-user-edit-form" @submit.prevent="onSubmit">
    <div class="row">
      <div class="col-12 col-md-6">
        <FormInput v-model="username" v-bind="usernameProps" name="username" />
        <FormInput v-model="email" v-bind="emailProps" name="email" />
        <FormToggle
          v-model="superAdmin"
          v-bind="superAdminProps"
          translation-key="adminUser.superAdmin"
          name="superAdmin"
          align-with-fields
        />
      </div>
      <div class="col-12 col-md-6">
        <FormInput
          v-model="password"
          v-bind="passwordProps"
          type="password"
          name="password"
        />
        <FormInput
          v-model="passwordConfirmation"
          v-bind="passwordConfirmationProps"
          translation-key="adminUser.passwordConfirmation"
          type="password"
          name="passwordConfirmation"
        />
      </div>
    </div>
    <AdminUserResourceAccess v-if="!superAdmin" v-model="resourceAccess" />
    <FormActions
      :submitting="submitting"
      form-id="admin-admin-user-edit-form"
      :dirty="meta.dirty || meta.touched"
      @cancel="handleCancel"
    />
  </form>
  <section v-if="sessionStore.isSuperAdmin" class="admin-user-api-tokens">
    <Heading>{{ t("headlines.admin.apiTokens.index") }}</Heading>
    <AdminApiTokensList
      :tokens="apiTokens || []"
      :loading="apiTokensLoading"
      :admin-user-id="adminUser.id"
    />
  </section>
</template>

<style lang="scss" scoped>
.admin-user-api-tokens {
  margin-top: 32px;
}
</style>
