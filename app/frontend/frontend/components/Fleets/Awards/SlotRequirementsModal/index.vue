<script lang="ts">
export default {
  name: "FleetSlotRequirementsModal",
};
</script>

<script lang="ts" setup>
import Modal from "@/shared/components/AppModal/Inner/index.vue";
import BaseSelect from "@/shared/components/base/Select/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { useComlink } from "@/shared/composables/useComlink";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { useFleetAwardOptions } from "@/frontend/composables/useFleetAwardOptions";
import { useUpdateFleetEventSlot, type FleetEventSlot } from "@/services/fyApi";

type Props = {
  fleetSlug: string;
  slot: FleetEventSlot;
};

const props = defineProps<Props>();

const { t } = useI18n();

const comlink = useComlink();

const { displaySuccess, displayAlert } = useAppNotifications();

const { options } = useFleetAwardOptions(() => props.fleetSlug);

const selected = ref<string[]>([...(props.slot.requiredAwardIds ?? [])]);

const mutation = useUpdateFleetEventSlot();

const submitting = ref(false);

const save = async () => {
  submitting.value = true;

  await mutation
    .mutateAsync({
      id: props.slot.id,
      data: { requiredAwardIds: selected.value },
    })
    .then(() => {
      comlink.emit("fleet-event-children-changed");
      comlink.emit("close-modal", true);

      displaySuccess({ text: t("fleetAwards.messages.save.success") });
    })
    .catch(() => {
      displayAlert({ text: t("fleetAwards.messages.save.failure") });
    })
    .finally(() => {
      submitting.value = false;
    });
};
</script>

<template>
  <Modal
    :title="t('fleetAwards.headlines.slotRequirements')"
    :eyebrow="slot.title"
  >
    <p class="slot-requirements-hint">
      {{ t("fleetAwards.labels.slotRequirementsHint") }}
    </p>
    <BaseSelect
      v-model="selected"
      name="required-awards"
      :options="options"
      :label="t('fleetAwards.labels.requiredAwards')"
      :multiple="true"
      :searchable="true"
      :unsorted="true"
    />
    <template #footer>
      <Btn
        :loading="submitting"
        data-test="save-slot-requirements"
        @click="save"
      >
        {{ t("actions.save") }}
      </Btn>
    </template>
  </Modal>
</template>

<style lang="scss" scoped>
.slot-requirements-hint {
  margin-top: 0;
  color: var(--color-text-dim);
}
</style>
