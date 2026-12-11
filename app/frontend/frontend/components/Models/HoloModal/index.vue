<script lang="ts">
export default {
  name: "ModelHoloModal",
};
</script>

<script lang="ts" setup>
import {
  LOADOUT_ELEVATION,
  STAGE_AZIMUTH,
  STAGE_FRAMING_AZIMUTH,
} from "@/shared/components/HoloViewer/stagePose";
import ModelLoadoutHolo from "@/frontend/components/Models/LoadoutHolo/index.vue";
import { useLoadoutHolo } from "@/frontend/composables/useLoadoutHolo";
import Btn from "@/shared/components/base/Btn/index.vue";
import HoloViewerModal from "@/shared/components/HoloViewer/Modal/index.vue";
import { FeatureFlagName, type Model } from "@/services/fyApi";
import BetaBadge from "@/shared/components/BetaBadge/index.vue";
import BtnGroup from "@/shared/components/base/BtnGroup/index.vue";
import ViewInArBtn from "@/frontend/components/Models/ViewInArBtn/index.vue";
import ModelHoloPaintMenu from "@/frontend/components/Models/HoloPaintMenu/index.vue";
import {
  type ModelStateEnum,
  useModelStates,
} from "@/frontend/composables/useModelStates";
import { useModelsStore } from "@/frontend/stores/models";
import { storeToRefs } from "pinia";
import { useModelHolo } from "@/frontend/composables/useModelHolo";
import { useHoloQuery } from "@/frontend/composables/useHoloQuery";
import { useI18n } from "@/shared/composables/useI18n";

type Props = {
  model: Model;
  // Opened as the ship's viewer page, whose address carries the holo shown.
  syncQuery?: boolean;
  textured?: boolean;
  paintId?: string;
};

const props = defineProps<Props>();

const { t } = useI18n();

// The ship page's own selection, so a pose picked here is the one it shows
// on the way back.
const modelsStore = useModelsStore();

const { modelState } = storeToRefs(modelsStore);

const { availableStates, holoStates, resolveState } = useModelStates(
  () => props.model,
);

const activeState = computed(() => resolveState(modelState.value));

const setModelState = (state: ModelStateEnum) => {
  modelsStore.setModelState(state);
};

const {
  texturedHolo,
  texturedHoloAvailable,
  toggleTexturedHolo,
  holoPaints,
  holoPaintId,
  holoModel,
} = useModelHolo(
  () => props.model,
  () => activeState.value,
  { textured: props.textured, paintId: props.paintId },
);

if (props.syncQuery) {
  useHoloQuery(() => ({
    textured: texturedHoloAvailable.value && texturedHolo.value,
    paint: holoPaintId.value,
  }));
}

const {
  loadoutHolo,
  loadoutHoloAvailable,
  loadoutHoloShown,
  toggleLoadoutHolo,
} = useLoadoutHolo(() => props.model.slug, true, texturedHolo);

// A textured holo that will not draw falls back to the plain one, and the
// address with it, so a copied link does not carry the failure on.
const holoUnavailable = () => {
  if (holoModel.value?.textured) texturedHolo.value = false;
};

const quickLookOpen = ref(false);
</script>

<template>
  <HoloViewerModal
    :models="holoModel ? [holoModel] : []"
    :azimuth="STAGE_AZIMUTH"
    :framing-azimuth="STAGE_FRAMING_AZIMUTH"
    :suspended="quickLookOpen"
    @unavailable="holoUnavailable"
  >
    <template v-if="loadoutHoloShown" #viewer>
      <ModelLoadoutHolo
        :model-slug="model.slug"
        :state="activeState"
        :azimuth="STAGE_AZIMUTH"
        :framing-azimuth="STAGE_FRAMING_AZIMUTH"
        :orbit-elevation="LOADOUT_ELEVATION"
        test-id="model-holo-modal-loadout-holo"
        @unavailable="loadoutHolo = false"
      />
    </template>
    <template #groups>
      <BtnGroup
        v-if="holoStates.length > 1"
        segmented
        data-test="model-holo-modal-states"
      >
        <Btn
          v-for="holoState in availableStates"
          :key="holoState"
          :active="activeState === holoState"
          :data-test="`model-holo-modal-state-${holoState}`"
          @click="setModelState(holoState)"
        >
          {{ t(`labels.model.state.${holoState}`) }}
        </Btn>
      </BtnGroup>
    </template>
    <template #controls>
      <ViewInArBtn
        :model="model"
        active
        :displayed-holo-url="holoModel?.path"
        @quick-look="quickLookOpen = true"
        @quick-look-end="quickLookOpen = false"
      />
      <Btn
        v-if="texturedHoloAvailable"
        :active="texturedHolo"
        v-tooltip="t('labels.texturedHolo')"
        :aria-label="t('labels.texturedHolo')"
        data-test="model-holo-modal-textured"
        @click="toggleTexturedHolo"
      >
        <i class="fa-duotone fa-palette" />
        <BetaBadge
          :feature="FeatureFlagName.HOLO_TEXTURED"
          in-control
          compact
        />
      </Btn>
      <Btn
        v-if="loadoutHoloAvailable"
        v-tooltip="t('labels.loadoutHolo')"
        :active="loadoutHoloShown"
        :aria-label="t('labels.loadoutHolo')"
        :aria-pressed="loadoutHoloShown"
        data-test="model-holo-modal-loadout"
        @click="toggleLoadoutHolo"
      >
        <i class="fa-duotone fa-crosshairs" />
      </Btn>
      <ModelHoloPaintMenu
        v-if="texturedHoloAvailable && texturedHolo && holoPaints.length"
        expand-left
        data-test="model-holo-modal-paint"
        v-model="holoPaintId"
        :paints="holoPaints"
      />
    </template>
  </HoloViewerModal>
</template>
