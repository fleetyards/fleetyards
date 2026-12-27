<script lang="ts">
export default {
  name: "LoadoutOwner",
};
</script>

<script lang="ts" setup>
import type { ListedLoadoutOwner } from "@/services/fyApi";
import { useI18n } from "@/shared/composables/useI18n";

type Props = {
  owner: ListedLoadoutOwner;
};

defineProps<Props>();

const { t } = useI18n();
</script>

<template>
  <span class="loadout-owner" data-test="loadout-owner">
    {{ t("labels.loadout.by") }}
    <router-link
      v-if="owner.publicHangar"
      :to="{ name: 'hangar-public', params: { username: owner.username } }"
    >
      {{ owner.username }}
    </router-link>
    <template v-else>{{ owner.username }}</template>
  </span>
</template>

<style lang="scss" scoped>
.loadout-owner {
  color: var(--color-text-dim);
  font-size: 0.8125rem;
}
</style>
