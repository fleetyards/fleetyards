<script lang="ts">
export default {
  name: "FleetAwardCatalogueModal",
};
</script>

<script lang="ts" setup>
import Modal from "@/shared/components/AppModal/Inner/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import AwardMark from "@/frontend/components/Fleets/Awards/AwardMark/index.vue";
import { useI18n } from "@/shared/composables/useI18n";
import { useComlink } from "@/shared/composables/useComlink";
import { useAppNotifications } from "@/shared/composables/useAppNotifications";
import {
  useAdoptFleetAwards,
  useFleetAwardCatalogue,
  type FleetAwardCatalogueAward,
} from "@/services/fyApi";

type Props = {
  fleetSlug: string;
};

const props = defineProps<Props>();

const { t } = useI18n();

const comlink = useComlink();

const { displaySuccess, displayAlert } = useAppNotifications();

const { data, isLoading } = useFleetAwardCatalogue(() => props.fleetSlug);

const awardsOf = (kind: FleetAwardCatalogueAward["kind"]) =>
  (data.value?.awards ?? []).filter((award) => award.kind === kind);

const sections = computed(() => [
  {
    key: "qualification" as const,
    title: t("fleetAwards.labels.kindsPlural.qualification"),
    awards: awardsOf("qualification"),
  },
  {
    key: "commendation" as const,
    title: t("fleetAwards.labels.kindsPlural.commendation"),
    awards: awardsOf("commendation"),
  },
]);

const tracks = computed(() => data.value?.tracks ?? []);

const picked = ref<string[]>([]);

const toggle = (key: string) => {
  picked.value = picked.value.includes(key)
    ? picked.value.filter((entry) => entry !== key)
    : [...picked.value, key];
};

const isPicked = (key: string) => picked.value.includes(key);

const adoptMutation = useAdoptFleetAwards();

const submitting = ref(false);

const adopt = async () => {
  submitting.value = true;

  await adoptMutation
    .mutateAsync({
      fleetSlug: props.fleetSlug,
      data: { keys: picked.value },
    })
    .then(() => {
      comlink.emit("fleet-awards-update");
      comlink.emit("close-modal", true);

      displaySuccess({ text: t("fleetAwards.messages.adopt.success") });
    })
    .catch(() => {
      displayAlert({ text: t("fleetAwards.messages.adopt.failure") });
    })
    .finally(() => {
      submitting.value = false;
    });
};
</script>

<template>
  <Modal :title="t('fleetAwards.headlines.catalogue')">
    <p class="catalogue-hint">{{ t("fleetAwards.labels.catalogueHint") }}</p>

    <section v-for="section in sections" :key="section.key">
      <h3 class="catalogue-heading">{{ section.title }}</h3>
      <div class="catalogue-grid">
        <button
          v-for="award in section.awards"
          :key="award.key"
          type="button"
          class="catalogue-entry"
          :class="{ 'catalogue-entry--picked': isPicked(award.key) }"
          :disabled="award.adopted || isLoading"
          :aria-pressed="isPicked(award.key)"
          :data-test="`catalogue-${award.key}`"
          @click="toggle(award.key)"
        >
          <AwardMark class="catalogue-entry__mark" :award="award" />
          <span class="catalogue-entry__text">
            <strong>{{ award.name }}</strong>
            <small>{{ award.description }}</small>
          </span>
          <small v-if="award.adopted" class="catalogue-entry__state">
            {{ t("fleetAwards.labels.adopted") }}
          </small>
        </button>
      </div>
    </section>

    <section>
      <h3 class="catalogue-heading">{{ t("fleetAwards.labels.tracks") }}</h3>
      <div class="catalogue-grid">
        <button
          v-for="track in tracks"
          :key="track.key"
          type="button"
          class="catalogue-entry"
          :class="{ 'catalogue-entry--picked': isPicked(track.key) }"
          :disabled="track.adopted || isLoading"
          :aria-pressed="isPicked(track.key)"
          :data-test="`catalogue-${track.key}`"
          @click="toggle(track.key)"
        >
          <AwardMark
            class="catalogue-entry__mark"
            :award="{ kind: 'rank', symbol: track.symbol }"
          />
          <span class="catalogue-entry__text">
            <strong>{{ track.name }}</strong>
            <small>{{ track.steps.join(" › ") }}</small>
          </span>
          <small v-if="track.adopted" class="catalogue-entry__state">
            {{ t("fleetAwards.labels.adopted") }}
          </small>
        </button>
      </div>
    </section>

    <template #footer>
      <Btn :disabled="!picked.length" :loading="submitting" @click="adopt">
        {{ t("fleetAwards.actions.adopt", { count: picked.length }) }}
      </Btn>
    </template>
  </Modal>
</template>

<style lang="scss" scoped>
.catalogue-hint {
  margin-top: 0;
  color: var(--color-text-dim);
}

.catalogue-heading {
  margin: 20px 0 10px;
  font-size: 1.05em;
}

.catalogue-grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(240px, 1fr));
  gap: 8px;
}

.catalogue-entry {
  display: flex;
  align-items: flex-start;
  gap: 12px;
  padding: 10px 12px;
  text-align: left;
  color: var(--color-text);
  background: transparent;
  border: 1px solid var(--color-edge-soft);
  border-radius: 8px;
  cursor: pointer;

  &:disabled {
    cursor: default;
    opacity: 0.55;
  }

  &:focus-visible {
    outline: 2px solid var(--color-primary);
    outline-offset: 2px;
  }
}

.catalogue-entry--picked {
  border-color: var(--color-primary);
  background: color-mix(in srgb, var(--color-primary) 14%, transparent);
}

.catalogue-entry__mark {
  flex: none;
  width: 1.8em;
  font-size: 1.4em;
  color: var(--color-primary);
}

.catalogue-entry__text {
  display: flex;
  flex-direction: column;
  gap: 2px;
  min-width: 0;

  small {
    color: var(--color-text-dim);
  }
}

.catalogue-entry__state {
  margin-left: auto;
  color: var(--color-text-dim);
  white-space: nowrap;
}
</style>
