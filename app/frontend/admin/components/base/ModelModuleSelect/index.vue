<script lang="ts">
export default {
  name: "ModelModuleSelect",
};
</script>

<script lang="ts" setup>
import { useListModelModules as useListModelModulesQuery } from "@/services/fyAdminApi";
import BaseSelect from "@/shared/components/base/Select/index.vue";

type Props = {
  name: string;
  // The ship whose modules are offered. One that takes none offers no select.
  modelId?: string;
  translationKey: string;
};

const props = defineProps<Props>();

const modelValue = defineModel<string | null>();

const queryParams = computed(() => ({
  perPage: "100",
  q: {
    moduleHardpointsModelIdEq: props.modelId,
  },
}));

const { data } = useListModelModulesQuery(queryParams, {
  query: {
    enabled: computed(() => !!props.modelId),
  },
});

const options = computed(() =>
  props.modelId
    ? (data.value?.items || []).map((item) => ({
        label: item.name,
        value: item.id,
      }))
    : [],
);
</script>

<template>
  <BaseSelect
    v-if="options.length"
    v-model="modelValue"
    :name="name"
    :options="options"
    :translation-key="translationKey"
    :multiple="false"
    nullable
    no-label
    inline
  />
</template>
