<script lang="ts">
export default {
  name: "OverlayPage",
};
</script>

<script lang="ts" setup>
import Heading from "@/shared/components/base/Heading/index.vue";
import { HeadingLevelEnum } from "@/shared/components/base/Heading/types";
import Panel from "@/shared/components/base/Panel/index.vue";
import Pill from "@/shared/components/base/Pill/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import {
  BtnSizesEnum,
  BtnVariantsEnum,
} from "@/shared/components/base/Btn/types";
import { useI18n } from "@/shared/composables/useI18n";
import {
  OVERLAY_DOWNLOAD_URL,
  OVERLAY_ISSUES_URL,
  OVERLAY_RELEASES_URL,
  OVERLAY_REPO_URL,
} from "@/frontend/utils/overlayDownload";
import compareImage from "@/images/overlay/compare.webp";
import vitalsImage from "@/images/overlay/vitals.webp";

const { t } = useI18n();

const features = ["search", "vitals", "sync", "squads"] as const;

const notes = [
  "window",
  "telemetry",
  "privacy",
  "unsigned",
  "updates",
] as const;

// Typed into the game's console, so it is the same in every language.
const TELEMETRY_COMMAND = "server.game.telemetry.enabled 1";
</script>

<template>
  <div class="overlay-page" data-test="overlay">
    <Heading hero>
      <span class="overlay-page__title">
        {{ t("headlines.overlay.index") }}
        <Pill variant="warning" uppercase>{{ t("betaBadge.label") }}</Pill>
      </span>
    </Heading>

    <Panel inset>
      <div class="overlay-page__body">
        <p class="overlay-page__lede">{{ t("texts.overlay.lede") }}</p>

        <div class="overlay-page__actions">
          <Btn
            :href="OVERLAY_DOWNLOAD_URL"
            :size="BtnSizesEnum.LG"
            data-test="overlay-download"
          >
            <i class="fa-light fa-download" />
            {{ t("actions.overlay.download") }}
          </Btn>
          <Btn
            :href="OVERLAY_REPO_URL"
            :size="BtnSizesEnum.LG"
            :variant="BtnVariantsEnum.GHOST"
            data-test="overlay-source"
          >
            <i class="fa-brands fa-github" />
            {{ t("actions.overlay.source") }}
          </Btn>
        </div>

        <p class="overlay-page__note">{{ t("texts.overlay.beta") }}</p>

        <img
          :src="compareImage"
          :alt="t('texts.overlay.images.compare')"
          width="1040"
          height="640"
          class="overlay-page__shot"
        />
      </div>
    </Panel>

    <Panel inset>
      <div class="overlay-page__body">
        <Heading :level="HeadingLevelEnum.H2" size="lg">
          {{ t("headlines.overlay.features") }}
        </Heading>

        <div class="overlay-page__features">
          <dl class="overlay-page__list">
            <div v-for="feature in features" :key="feature">
              <dt>{{ t(`labels.overlay.features.${feature}`) }}</dt>
              <dd>{{ t(`texts.overlay.features.${feature}`) }}</dd>
            </div>
          </dl>
          <img
            :src="vitalsImage"
            :alt="t('texts.overlay.images.vitals')"
            width="280"
            height="178"
            class="overlay-page__vitals"
            loading="lazy"
          />
        </div>
      </div>
    </Panel>

    <Panel inset>
      <div class="overlay-page__body">
        <Heading :level="HeadingLevelEnum.H2" size="lg">
          {{ t("headlines.overlay.notes") }}
        </Heading>

        <dl class="overlay-page__list">
          <div v-for="note in notes" :key="note">
            <dt>{{ t(`labels.overlay.notes.${note}`) }}</dt>
            <dd>
              {{ t(`texts.overlay.notes.${note}`) }}
              <code v-if="note === 'telemetry'">{{ TELEMETRY_COMMAND }}</code>
            </dd>
          </div>
        </dl>

        <div class="overlay-page__actions">
          <Btn :href="OVERLAY_ISSUES_URL" data-test="overlay-issues">
            {{ t("actions.overlay.report") }}
          </Btn>
          <Btn
            :href="OVERLAY_RELEASES_URL"
            :variant="BtnVariantsEnum.GHOST"
            data-test="overlay-releases"
          >
            {{ t("actions.overlay.releases") }}
          </Btn>
        </div>
      </div>
    </Panel>
  </div>
</template>

<style lang="scss" scoped>
.overlay-page {
  max-width: 960px;
  margin-inline: auto;
}

.overlay-page__title {
  display: inline-flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 0.75rem;
}

.overlay-page__body {
  display: flex;
  flex-direction: column;
  gap: 20px;
  padding-bottom: 20px;
}

.overlay-page__lede {
  margin: 0;
  font-size: 1.0625rem;
  line-height: 1.6;
}

.overlay-page__actions {
  display: flex;
  flex-wrap: wrap;
  gap: 10px;
}

.overlay-page__note {
  margin: 0;
  color: var(--color-text-dim);
  font-size: 0.82rem;
  line-height: 1.45;
}

.overlay-page__shot {
  width: 100%;
  height: auto;
}

.overlay-page__features {
  display: flex;
  flex-wrap: wrap;
  gap: 24px;
  align-items: flex-start;

  .overlay-page__list {
    flex: 1 1 320px;
  }
}

.overlay-page__vitals {
  flex: none;
  max-width: 100%;
  height: auto;
}

.overlay-page__list {
  display: flex;
  flex-direction: column;
  gap: 16px;
  margin: 0;
  line-height: 1.5;

  dt {
    color: var(--color-lifted);
    font-weight: 600;
  }

  dd {
    margin: 0;
  }

  code {
    overflow-wrap: anywhere;
  }
}
</style>
