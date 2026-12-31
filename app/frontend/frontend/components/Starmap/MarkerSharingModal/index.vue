<script lang="ts">
export default {
  name: "StarmapMarkerSharingModal",
};
</script>

<script lang="ts" setup>
import { useQueryClient } from "@tanstack/vue-query";
import Modal from "@/shared/components/AppModal/Inner/index.vue";
import { useModalDirty } from "@/shared/components/AppModal/dirty";
import Btn from "@/shared/components/base/Btn/index.vue";
import { BtnTypesEnum } from "@/shared/components/base/Btn/types";
import FormToggle from "@/shared/components/base/FormToggle/index.vue";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import { useComlink } from "@/shared/composables/useComlink";
import { useI18n } from "@/shared/composables/useI18n";
import {
  type FleetRef,
  type Marker,
  getMarkersQueryKey,
  useCurrentSquad,
  useShareMarker,
} from "@/services/fyApi";

type Props = {
  marker: Marker;
  // Those the reader can share with.
  fleets: FleetRef[];
  friendCount: number;
};

const props = defineProps<Props>();

const { t } = useI18n();
const { displaySuccess, displayAlert } = useAppNotifications();
const comlink = useComlink();
const queryClient = useQueryClient();

const { data: currentSquad, isSuccess: squadKnown } = useCurrentSquad();

// Without a squad the answer is empty.
const noSquad = computed(() => squadKnown.value && !currentSquad.value);

const squad = ref(props.marker.squad);
const friends = ref(props.marker.friends);
const sharedFleets = props.marker.fleets.map((fleet) => fleet.id);
const fleetIds = ref([...sharedFleets]);

const toggleFleet = (id: string, on: boolean) => {
  fleetIds.value = on
    ? [...fleetIds.value, id]
    : fleetIds.value.filter((other) => other !== id);
};

useModalDirty(
  computed(
    () =>
      squad.value !== props.marker.squad ||
      friends.value !== props.marker.friends ||
      fleetIds.value.length !== sharedFleets.length ||
      fleetIds.value.some((id) => !sharedFleets.includes(id)),
  ),
);

const { mutateAsync: share, isPending: saving } = useShareMarker();

const save = async () => {
  if (saving.value) return;

  try {
    await share({
      id: props.marker.id,
      data: {
        squad: squad.value && !noSquad.value,
        friends: friends.value,
        fleetIds: fleetIds.value,
      },
    });
  } catch (error) {
    // Says why, such as that too many are shared already.
    const reason = (error as { response?: { data?: { message?: string } } })
      .response?.data?.message;
    displayAlert({ text: reason || t("starmap.markers.sharing.failed") });
    return;
  }

  void queryClient.invalidateQueries({ queryKey: getMarkersQueryKey() });
  displaySuccess({
    text: t("starmap.markers.sharing.saved", { name: props.marker.name }),
  });
  comlink.emit("close-modal", true);
};
</script>

<template>
  <Modal
    :eyebrow="marker.name"
    :title="t('starmap.markers.sharing.title')"
    :loading="saving"
  >
    <form
      id="starmap-marker-sharing"
      class="starmap-marker-sharing"
      @submit.prevent="save"
    >
      <p class="starmap-marker-sharing__hint">
        {{ t("starmap.markers.sharing.hint") }}
      </p>
      <FormToggle
        name="squad"
        switch-end
        :label="t('starmap.markers.sharing.squad')"
        :description="
          noSquad ? t('starmap.markers.sharing.noSquad') : undefined
        "
        :model-value="squad && !noSquad"
        :disabled="noSquad || saving"
        @update:model-value="squad = $event"
      />
      <FormToggle
        name="friends"
        switch-end
        :label="t('starmap.markers.sharing.friends', { count: friendCount })"
        :model-value="friends"
        :disabled="saving"
        @update:model-value="friends = $event"
      />
      <FormToggle
        v-for="fleet in fleets"
        :key="fleet.id"
        :name="`fleet-${fleet.slug}`"
        switch-end
        :label="fleet.name"
        :model-value="fleetIds.includes(fleet.id)"
        :disabled="saving"
        @update:model-value="toggleFleet(fleet.id, $event)"
      />
    </form>

    <template #footer>
      <Btn
        :type="BtnTypesEnum.SUBMIT"
        form="starmap-marker-sharing"
        :loading="saving"
        data-test="starmap-marker-sharing-save"
      >
        {{ t("actions.save") }}
      </Btn>
    </template>
  </Modal>
</template>

<style lang="scss" scoped>
.starmap-marker-sharing {
  display: flex;
  flex-direction: column;
  gap: 14px;

  &__hint {
    margin: 0;
    color: var(--color-text-dim);
  }
}
</style>
