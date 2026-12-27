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
  OVERLAY_DOWNLOADS,
  OVERLAY_ISSUES_URL,
  OVERLAY_RELEASES_URL,
  OVERLAY_REPO_URL,
  overlaySystem,
} from "@/frontend/utils/overlayDownload";
import compareImage from "@/images/overlay/compare.webp";
import dashboardImage from "@/images/overlay/dashboard.webp";
import squadImage from "@/images/overlay/squad.webp";
import syncImage from "@/images/overlay/sync.webp";
import vitalsImage from "@/images/overlay/vitals.webp";

const { t } = useI18n();

const system = overlaySystem();
const download = OVERLAY_DOWNLOADS.find((file) => file.system === system)!;
const otherDownloads = OVERLAY_DOWNLOADS.filter((file) => file !== download);

// What the overlay is for. The quick search is an extra and comes after it.
const features = [
  { name: "sync", image: syncImage, alt: "sync" },
  { name: "squads", image: squadImage, alt: "squad" },
] as const;

const notes = [
  "window",
  "telemetry",
  "privacy",
  system === "linux" ? "linux" : "unsigned",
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
            :href="download.url"
            :size="BtnSizesEnum.LG"
            data-test="overlay-download"
          >
            <i class="fa-light fa-download" />
            {{ t(`actions.overlay.download.${system}`) }}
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

        <p class="overlay-page__note overlay-page__others">
          {{ t("labels.overlay.otherDownloads") }}
          <a
            v-for="file in otherDownloads"
            :key="file.name"
            :href="file.url"
            :data-test="`overlay-download-${file.name}`"
            >{{ file.label }}</a
          >
        </p>

        <p class="overlay-page__note">{{ t("texts.overlay.beta") }}</p>
      </div>
    </Panel>

    <Panel inset>
      <div class="overlay-page__body">
        <Heading :level="HeadingLevelEnum.H2" size="xl">
          {{ t("headlines.overlay.features") }}
        </Heading>

        <section
          v-for="feature in features"
          :key="feature.name"
          class="overlay-page__feature"
          :data-test="`overlay-feature-${feature.name}`"
        >
          <div class="overlay-page__copy">
            <Heading :level="HeadingLevelEnum.H3" size="lg">
              {{ t(`labels.overlay.features.${feature.name}`) }}
            </Heading>
            <p>{{ t(`texts.overlay.features.${feature.name}`) }}</p>
          </div>
          <img
            :src="feature.image"
            :alt="t(`texts.overlay.images.${feature.alt}`)"
            width="960"
            height="700"
            class="overlay-page__shot"
          />
        </section>

        <section
          class="overlay-page__feature overlay-page__feature--hud"
          data-test="overlay-feature-vitals"
        >
          <div class="overlay-page__copy">
            <Heading :level="HeadingLevelEnum.H3" size="lg">
              {{ t("labels.overlay.features.vitals") }}
            </Heading>
            <p>{{ t("texts.overlay.features.vitals") }}</p>
          </div>
          <img
            :src="vitalsImage"
            :alt="t('texts.overlay.images.vitals')"
            width="280"
            height="334"
            class="overlay-page__vitals"
            loading="lazy"
          />
        </section>

        <section
          class="overlay-page__feature"
          data-test="overlay-feature-dashboard"
        >
          <div class="overlay-page__copy">
            <Heading :level="HeadingLevelEnum.H3" size="lg">
              {{ t("labels.overlay.features.dashboard") }}
            </Heading>
            <p>{{ t("texts.overlay.features.dashboard") }}</p>
          </div>
          <img
            :src="dashboardImage"
            :alt="t('texts.overlay.images.dashboard')"
            width="1200"
            height="875"
            class="overlay-page__shot"
            loading="lazy"
          />
        </section>
      </div>
    </Panel>

    <Panel inset>
      <div class="overlay-page__body">
        <Heading :level="HeadingLevelEnum.H2" size="xl">
          {{ t("headlines.overlay.extra") }}
        </Heading>

        <div class="overlay-page__extra" data-test="overlay-feature-search">
          <dl class="overlay-page__list">
            <div>
              <dt>{{ t("labels.overlay.features.search") }}</dt>
              <dd>{{ t("texts.overlay.features.search") }}</dd>
            </div>
          </dl>
          <img
            :src="compareImage"
            :alt="t('texts.overlay.images.compare')"
            width="1040"
            height="640"
            class="overlay-page__compare"
            loading="lazy"
          />
        </div>
      </div>
    </Panel>

    <Panel inset>
      <div class="overlay-page__body">
        <Heading :level="HeadingLevelEnum.H2" size="xl">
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

.overlay-page__others {
  display: flex;
  flex-wrap: wrap;
  gap: 4px 14px;
}

.overlay-page__feature {
  display: grid;
  grid-template-columns: minmax(0, 2fr) minmax(0, 3fr);
  gap: 28px;
  align-items: center;

  & + & {
    margin-top: 12px;
  }

  @media (max-width: 767px) {
    grid-template-columns: minmax(0, 1fr);
    gap: 14px;
  }
}

.overlay-page__copy p {
  margin: 8px 0 0;
  line-height: 1.6;
}

.overlay-page__shot {
  width: 100%;
  height: auto;
  border: 1px solid var(--color-edge-soft);
  border-radius: 8px;
}

.overlay-page__vitals {
  justify-self: center;
  max-width: 100%;
  height: auto;
  border-radius: 12px;
}

.overlay-page__extra {
  display: flex;
  flex-wrap: wrap;
  gap: 24px;
  align-items: center;

  .overlay-page__list {
    flex: 1 1 280px;
  }
}

.overlay-page__compare {
  flex: 0 1 400px;
  min-width: 0;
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
