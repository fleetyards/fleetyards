<script lang="ts">
export default {
  name: "LoadoutContracts",
};
</script>

<script lang="ts" setup>
import type { SystemLoadout } from "@/frontend/composables/useSystemLoadouts";
import { useI18n } from "@/shared/composables/useI18n";

type Props = {
  loadout: SystemLoadout;
};

const props = defineProps<Props>();

const { t } = useI18n();

const contracts = computed(() =>
  "contracts" in props.loadout ? (props.loadout.contracts ?? []) : [],
);
</script>

<template>
  <div
    v-if="contracts.length"
    class="loadout-contracts"
    data-test="loadout-contracts"
  >
    {{ t("labels.loadout.rewardOf") }}
    <template v-for="(contract, index) in contracts" :key="contract.slug">
      <template v-if="index">, </template>
      <router-link :to="{ name: 'mission', params: { slug: contract.slug } }">{{
        contract.name
      }}</router-link>
    </template>
  </div>
</template>

<style lang="scss" scoped>
.loadout-contracts {
  color: var(--color-text-dim);
  font-size: 0.8125rem;
}
</style>
