<script lang="ts">
export default {
  name: "AsyncData",
};
</script>

<script lang="ts" setup>
import NotFound from "@/shared/components/NotFound/index.vue";
import Forbidden from "@/shared/components/Forbidden/index.vue";
import SubscriptionRequired from "@/shared/components/SubscriptionRequired/index.vue";
import ServerError from "@/shared/components/ServerError/index.vue";
import Offline from "@/shared/components/Offline/index.vue";
import ClientError from "@/shared/components/ClientError/index.vue";
import Loader from "@/shared/components/Loader/index.vue";
import {
  type AsyncStatus,
  ErrorTypesEnum,
} from "@/shared/components/AsyncData.types";
import { errorTypeFrom } from "@/shared/utils/ErrorTypes";

type Props = {
  asyncStatus: AsyncStatus;
  showSpinner?: boolean;
  // In the flow, holding room for itself, rather than over whatever follows:
  // for a section that has no height of its own while it loads.
  inlineSpinner?: boolean;
  hideError?: boolean;
};

const props = withDefaults(defineProps<Props>(), {
  showSpinner: true,
  inlineSpinner: false,
  hideError: false,
});

const error = computed(() => {
  return props.asyncStatus.error?.value;
});

const errorType = computed(() => errorTypeFrom(error.value));

const loading = computed(() => {
  return (
    (props.asyncStatus.isPending?.value ||
      props.asyncStatus.isFetching?.value ||
      props.asyncStatus.isLoading?.value) &&
    !props.asyncStatus.isRefetching?.value
  );
});
</script>

<template>
  <slot v-if="error && !hideError" name="error">
    <NotFound v-if="errorType === ErrorTypesEnum.NOT_FOUND" />
    <SubscriptionRequired
      v-else-if="errorType === ErrorTypesEnum.SUBSCRIPTION_REQUIRED"
    />
    <Forbidden v-else-if="errorType === ErrorTypesEnum.FORBIDDEN" />
    <Offline
      v-else-if="errorType === ErrorTypesEnum.OFFLINE"
      :retry="asyncStatus.refetch"
    />
    <ClientError v-else-if="errorType === ErrorTypesEnum.CLIENT_ERROR" />
    <ServerError v-else />
  </slot>
  <slot v-else-if="loading" name="loading">
    <Loader v-if="showSpinner" :loading="true" :inline="inlineSpinner" />
  </slot>
  <slot v-else-if="!error" name="resolved"></slot>
</template>
