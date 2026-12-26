<script lang="ts">
export default {
  name: "ShipDetailFitting",
};
</script>

<script lang="ts" setup>
import Btn from "@/shared/components/base/Btn/index.vue";
import { BtnSizesEnum } from "@/shared/components/base/Btn/types";
import Panel from "@/shared/components/base/Panel/index.vue";
import PanelBody from "@/shared/components/base/Panel/Body/index.vue";
import LoadoutPaint from "@/frontend/components/Loadout/Paint/index.vue";
import LoadoutChanges from "@/frontend/components/Loadout/Changes/index.vue";
import type { LoadoutMetric } from "@/frontend/composables/useLoadoutMetrics";
import type { SystemLoadout } from "@/frontend/composables/useSystemLoadouts";
import type { ModelModule } from "@/services/fyApi";
import { useI18n } from "@/shared/composables/useI18n";

type Props = {
  // The loadout the page shows the ship with.
  loadout?: SystemLoadout;
  // Or the modules picked in its slots, which no loadout holds yet.
  modules?: ModelModule[];
  changes?: LoadoutMetric[];
  loading?: boolean;
};

const props = withDefaults(defineProps<Props>(), {
  loadout: undefined,
  modules: () => [],
  changes: () => [],
  loading: false,
});

const emit = defineEmits<{ edit: []; reset: [] }>();

const { t } = useI18n();

const name = computed(
  () => props.loadout?.name ?? props.modules.map((mod) => mod.name).join(", "),
);

const editLabel = computed(() => {
  if (!props.loadout) return t("actions.vehicleLoadout.saveAsLoadout");

  return props.loadout.system
    ? t("actions.vehicleLoadout.customize")
    : t("actions.vehicleLoadout.editLoadout");
});
</script>

<template>
  <Panel
    :outer-spacing="false"
    :loading="loading"
    data-test="ship-detail-fitting"
  >
    <PanelBody>
      <div class="ship-detail-fitting__head">
        <div class="ship-detail-fitting__title">
          <span class="ship-detail-fitting__label">
            {{
              loadout
                ? t("labels.shipDetail.shownWithLoadout")
                : t("labels.shipDetail.shownWithModules")
            }}
          </span>
          <strong data-test="ship-detail-fitting-name">{{ name }}</strong>
          <LoadoutPaint
            v-if="loadout?.paint"
            :paint="loadout.paint"
            class="ship-detail-fitting__paint"
          />
        </div>
        <div class="ship-detail-fitting__actions">
          <Btn
            :size="BtnSizesEnum.SM"
            data-test="ship-detail-fitting-edit"
            @click="emit('edit')"
          >
            <i class="fa-light fa-screwdriver-wrench" />
            {{ editLabel }}
          </Btn>
          <Btn
            :size="BtnSizesEnum.SM"
            data-test="ship-detail-fitting-reset"
            @click="emit('reset')"
          >
            <i class="fa-light fa-rotate-left" />
            {{ t("actions.vehicleLoadout.showStock") }}
          </Btn>
        </div>
      </div>
      <LoadoutChanges
        v-if="changes.length"
        :title="t('labels.vehicleLoadout.againstStock')"
        :figures="changes"
        test-id="ship-detail-fitting-changes"
        class="ship-detail-fitting__changes"
      />
    </PanelBody>
  </Panel>
</template>

<style lang="scss" scoped>
.ship-detail-fitting__head {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
}

.ship-detail-fitting__title {
  display: flex;
  flex-direction: column;
  min-width: 0;
  overflow-wrap: anywhere;
}

.ship-detail-fitting__label {
  color: var(--color-text-dim);
  font-size: 0.75rem;
}

.ship-detail-fitting__paint {
  margin-top: 6px;
}

.ship-detail-fitting__actions {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
}

.ship-detail-fitting__changes {
  margin-top: 16px;
}
</style>
