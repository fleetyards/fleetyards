<script lang="ts">
export default {
  name: "EmbedPage",
};
</script>

<script lang="ts" setup>
import Panel from "@/shared/components/base/Panel/index.vue";
import PanelBody from "@/shared/components/base/Panel/Body/index.vue";
import BaseText from "@/shared/components/base/Text/index.vue";
import BaseTable from "@/shared/components/base/Table/index.vue";
import type { BaseTableCol } from "@/shared/components/base/Table/types";
import Heading from "@/shared/components/base/Heading/index.vue";
import {
  HeadingLevelEnum,
  HeadingSizeEnum,
} from "@/shared/components/base/Heading/types";
import PageHeader from "@/docs/components/PageHeader/index.vue";
import SectionHeading from "@/docs/components/SectionHeading/index.vue";
import CodeExample from "@/docs/components/CodeExample/index.vue";

const frontendEndpoint = window.FRONTEND_ENDPOINT;
const apiEndpoint = window.API_ENDPOINT;

const widgetExample = `<div id="fleetyards-view"></div>
<script>
  window.FleetYardsFleetchartConfig = {
    ships: ["100i", "300i", "600i-touring", "890-jump"],
    details: true,
    grouped: true,
    fleetchart: false,
  };
  (function () {
    var d = document, s = d.createElement("script");
    s.src = "${frontendEndpoint}/embed-v2.js#" + new Date().getTime();
    (d.head || d.body).appendChild(s);
  })();
<\/script>
<noscript>
  Please enable JavaScript to view this Fleetview powered by FleetYards.net.
</noscript>`;

const sources = [
  {
    key: "ships",
    icon: "fa-duotone fa-rocket-launch",
    option: "ships",
    title: "A list of ships",
    text: "Ship slugs, as many times as you want each ship to appear.",
    example: `ships: ["100i", "300i", "890-jump"]`,
  },
  {
    key: "users",
    icon: "fa-duotone fa-users",
    option: "users",
    title: "Hangars",
    text: "FleetYards.net usernames. Shows the ships in their public hangars.",
    example: `users: ["johndoe"]`,
  },
  {
    key: "fleet",
    icon: "fa-duotone fa-people-group",
    option: "fleetId",
    title: "A fleet",
    text: "A fleet's id. Its ship list has to be public.",
    example: `fleetId: "maru"`,
  },
];

interface Option {
  name: string;
  type: string;
  default: string;
  description: string;
}

const options: Option[] = [
  {
    name: "details",
    type: "boolean",
    default: "true",
    description: "Show each ship's details, or a minimal panel.",
  },
  {
    name: "grouped",
    type: "boolean",
    default: "true",
    description: "Show a ship listed more than once as one panel with a count.",
  },
  {
    name: "groupedButton",
    type: "boolean",
    default: "false",
    description: "Let visitors switch the grouping on and off.",
  },
  {
    name: "fleetchart",
    type: "boolean",
    default: "false",
    description: "Draw a fleetchart with the ships to scale instead of panels.",
  },
  {
    name: "fleetchartGrouped",
    type: "boolean",
    default: "false",
    description: "Group duplicate ships on the fleetchart.",
  },
  {
    name: "fleetchartScale",
    type: "number",
    default: "10",
    description:
      "The fleetchart's starting scale: 10 to 300 on desktop, 10 to 100 on phones.",
  },
  {
    name: "fleetchartSlider",
    type: "boolean",
    default: "false",
    description: "Show a slider that lets visitors change the scale.",
  },
];

const optionColumns: BaseTableCol<Option>[] = [
  { name: "name", label: "Option", width: "22%" },
  { name: "type", label: "Type", width: "12%" },
  { name: "default", label: "Default", width: "12%" },
  { name: "description", label: "Description" },
];
</script>

<template>
  <PageHeader
    eyebrow="Widget"
    title="Embed Fleetview"
    lead="Show ships, a hangar or a whole fleet on your own site, as ship panels or as a fleetchart drawn to scale. Paste the snippet where the list should appear and pick what it shows."
  />

  <div class="embed-setup">
    <div class="embed-setup__steps">
      <div class="embed-step">
        <span class="embed-step__number">1</span>
        <div>
          <Heading :level="HeadingLevelEnum.H3" :size="HeadingSizeEnum.LG" hero>
            Paste the snippet
          </Heading>
          <BaseText no-spacing muted>
            Put it where the list should render. The widget fills the
            <code>#fleetyards-view</code> element.
          </BaseText>
        </div>
      </div>
      <div class="embed-step">
        <span class="embed-step__number">2</span>
        <div>
          <Heading :level="HeadingLevelEnum.H3" :size="HeadingSizeEnum.LG" hero>
            Choose what it shows
          </Heading>
          <BaseText no-spacing muted>
            Give it ships, usernames or a fleet id, one of the three.
          </BaseText>
        </div>
      </div>
      <div class="embed-step">
        <span class="embed-step__number">3</span>
        <div>
          <Heading :level="HeadingLevelEnum.H3" :size="HeadingSizeEnum.LG" hero>
            Tune the look
          </Heading>
          <BaseText no-spacing muted>
            Switch to a fleetchart, group duplicates or let visitors scale it.
          </BaseText>
        </div>
      </div>
    </div>
    <CodeExample
      :code="widgetExample"
      language="html"
      title="Snippet"
      class="embed-setup__code"
    />
  </div>

  <SectionHeading
    title="What it shows"
    lead="Set one of these in window.FleetYardsFleetchartConfig."
  />
  <div class="embed-sources">
    <Panel
      v-for="source in sources"
      :key="source.key"
      variant="slim"
      :outer-spacing="false"
      fill-height
    >
      <PanelBody class="embed-sources__body">
        <i
          :class="source.icon"
          class="embed-sources__icon"
          aria-hidden="true"
        ></i>
        <Heading :level="HeadingLevelEnum.H3" :size="HeadingSizeEnum.XL" hero>
          {{ source.title }}
        </Heading>
        <BaseText no-spacing muted class="embed-sources__text">
          {{ source.text }}
        </BaseText>
        <code class="embed-sources__example">{{ source.example }}</code>
      </PanelBody>
    </Panel>
  </div>
  <BaseText muted class="embed-note">
    Ship slugs are listed at
    <a :href="`${apiEndpoint}/models/slugs`" target="_blank" rel="noopener">
      {{ apiEndpoint }}/models/slugs</a
    >.
  </BaseText>

  <SectionHeading title="Options" />
  <BaseTable
    :records="options"
    :columns="optionColumns"
    primary-key="name"
    data-test="embed-options"
  >
    <template #col-name="{ record }">
      <code class="embed-code">{{ record.name }}</code>
    </template>
    <template #col-default="{ record }">
      <code class="embed-code embed-code--dim">{{ record.default }}</code>
    </template>
  </BaseTable>
</template>

<style lang="scss" scoped>
.embed-setup {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(min(100%, 340px), 1fr));
  gap: 0 2rem;
  align-items: start;

  @media (min-width: 1200px) {
    grid-template-columns: minmax(0, 2fr) minmax(0, 3fr);
  }
}

.embed-setup__steps {
  display: flex;
  flex-direction: column;
  gap: 1.5rem;
  margin: 1.5rem 0;
  padding: 1.5rem;
  background: var(--color-surface);
  border: 1px solid var(--color-edge);
  border-radius: 12px;
}

.embed-setup__code {
  min-width: 0;
}

.embed-step {
  display: flex;
  gap: 1rem;
  align-items: flex-start;

  > div {
    display: flex;
    flex-direction: column;
    gap: 0.375rem;
  }

  code {
    font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
    font-size: 13px;
  }
}

.embed-step__number {
  flex: 0 0 auto;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: 2rem;
  height: 2rem;
  border: 1px solid var(--color-primary);
  border-radius: 999px;
  font-family: "Orbitron", sans-serif;
  font-size: 0.875rem;
  color: var(--color-primary);
}

.embed-sources {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(min(100%, 260px), 1fr));
  gap: 1.5rem;
  margin-bottom: 1rem;
}

.embed-sources__body {
  display: flex;
  flex-direction: column;
  gap: 0.625rem;
  height: 100%;
}

.embed-sources__icon {
  font-size: 1.5rem;
  color: var(--color-primary);
}

.embed-sources__text {
  flex-grow: 1;
}

.embed-sources__example {
  display: block;
  padding: 0.5rem 0.625rem;
  background: var(--color-field);
  border: 1px solid var(--color-edge);
  border-radius: 8px;
  font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
  font-size: 12.5px;
  overflow-wrap: anywhere;
}

.embed-note {
  max-width: 760px;
}

.embed-code {
  font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
  font-size: 13px;
  font-weight: 600;
  color: var(--color-lifted);
}

.embed-code--dim {
  font-weight: 400;
  color: var(--color-text-dim);
}
</style>
