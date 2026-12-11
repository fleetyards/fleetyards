<script lang="ts">
export default {
  name: "ToolsShareBtn",
};
</script>

<script lang="ts" setup>
import type { LocationQuery } from "vue-router";
import ShareBtn from "@/frontend/components/ShareBtn/index.vue";
import { useI18n } from "@/shared/composables/useI18n";

type Props = {
  // What the tool is set to. A bare address shares nothing, and would open on
  // whatever the reader left the tool with.
  query: LocationQuery;
};

const props = defineProps<Props>();

const { t } = useI18n();

const route = useRoute();
const router = useRouter();

const query = computed(() =>
  Object.fromEntries(
    Object.entries(props.query).filter(([, value]) => value != null),
  ),
);

const url = computed(
  () =>
    window.location.origin +
    router.resolve({ path: route.path, query: query.value }).href,
);
</script>

<template>
  <ShareBtn
    v-if="Object.keys(query).length"
    :url="url"
    :title="t(`headlines.${route.meta.title}`)"
    no-label
    data-test="tool-share"
  />
</template>
