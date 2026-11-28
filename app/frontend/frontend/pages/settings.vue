<script lang="ts" setup>
import TabNavView from "@/shared/components/TabNavView/index.vue";
import { routes as settingsRoutes } from "./settings/routes";
import { useSessionStore } from "@/frontend/stores/session";
import { checkFeatures } from "@/shared/utils/Access";
import { useFeatures } from "@/frontend/composables/useFeatures";

const sessionStore = useSessionStore();
const { isFeatureEnabled } = useFeatures();

const visibleRoutes = computed(() =>
  settingsRoutes.filter((route) =>
    checkFeatures(route.meta?.feature, isFeatureEnabled),
  ),
);
</script>

<template>
  <TabNavView
    :routes="visibleRoutes"
    :authenticated="sessionStore.isAuthenticated"
  />
</template>
