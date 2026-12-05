<script lang="ts">
export default {
  name: "DocsOverviewPage",
};
</script>

<script lang="ts" setup>
import type { RouteLocationRaw } from "vue-router";
import Panel from "@/shared/components/base/Panel/index.vue";
import PanelBody from "@/shared/components/base/Panel/Body/index.vue";
import BaseText from "@/shared/components/base/Text/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import Heading from "@/shared/components/base/Heading/index.vue";
import {
  HeadingLevelEnum,
  HeadingSizeEnum,
} from "@/shared/components/base/Heading/types";
import PageHeader from "@/docs/components/PageHeader/index.vue";
import SectionHeading from "@/docs/components/SectionHeading/index.vue";
import CodeExample from "@/docs/components/CodeExample/index.vue";
import FactList from "@/docs/components/FactList/index.vue";

const apiEndpoint = window.API_ENDPOINT;

const facts = [
  { label: "Base URL", value: apiEndpoint, mono: true },
  { label: "Format", value: "JSON, camelCase keys" },
  { label: "Authentication", value: "None for public data, OAuth 2 for users" },
  { label: "Rate limit", value: "5,000 / hour, 10,000 with a token" },
  { label: "Schema", value: "OpenAPI 3.1" },
];

interface Product {
  key: string;
  icon: string;
  title: string;
  text: string;
  topics: string[];
  to: RouteLocationRaw;
  cta: string;
  featured?: boolean;
}

const products: Product[] = [
  {
    key: "api",
    icon: "fa-duotone fa-brackets-curly",
    title: "Public API",
    text: "The data behind FleetYards.net, open to read without a key, and the player's own hangar and fleets with their consent.",
    topics: [
      "Ships & vehicles",
      "Components & loadouts",
      "Commodities & trade",
      "Locations & starmap",
      "Hangars",
      "Fleets",
    ],
    to: { name: "api-v1-schema" },
    cta: "API reference",
    featured: true,
  },
  {
    key: "oauth",
    icon: "fa-duotone fa-shield-check",
    title: "Sign in with FleetYards.net",
    text: "OAuth 2 and OpenID Connect, so your app can sign people in and act for them within the scopes they grant.",
    topics: ["Authorization Code + PKCE", "OpenID Connect", "Scopes"],
    to: { name: "api-auth-v1-guide" },
    cta: "OAuth guide",
  },
  {
    key: "game-sync",
    icon: "fa-duotone fa-satellite-dish",
    title: "Game Sync",
    text: "Upload what a desktop companion reads from the game: flights, where ships were left, aUEC and the tracked contract.",
    topics: ["Captain's log", "Ship locations", "Wallet & contract"],
    to: { name: "game-sync" },
    cta: "Game Sync API",
  },
  {
    key: "embed",
    icon: "fa-duotone fa-arrow-up-from-square",
    title: "Embed Widget",
    text: "Show a ship list or a fleetchart on your own site from a few lines of HTML.",
    topics: ["Ship lists", "Hangars", "Fleets"],
    to: { name: "embed" },
    cta: "Set up the widget",
  },
  {
    key: "media",
    icon: "fa-duotone fa-photo-film",
    title: "Media & Linking",
    text: "Logos, a banner and stable links for fleet sites, streams and videos.",
    topics: ["Logos", "Banner", "Link builder"],
    to: { name: "media" },
    cta: "Get the assets",
  },
];

const essentials = [
  {
    key: "authentication",
    icon: "fa-duotone fa-key",
    title: "Authentication",
    text: "When you need a token and how to send it.",
    to: { name: "api-v1-authentication" },
  },
  {
    key: "pagination",
    icon: "fa-duotone fa-layer-group",
    title: "Pagination",
    text: "Page sizes and walking a whole list.",
    to: { name: "api-v1-pagination" },
  },
  {
    key: "rate-limits",
    icon: "fa-duotone fa-gauge-high",
    title: "Rate limits",
    text: "Hourly budgets and the headers that track them.",
    to: { name: "api-v1-rate-limits" },
  },
  {
    key: "errors",
    icon: "fa-duotone fa-triangle-exclamation",
    title: "Errors",
    text: "Status codes and the error bodies behind them.",
    to: { name: "api-v1-errors" },
  },
];

const quickStart = `curl '${apiEndpoint}/models?perPage=1'`;

const quickStartResponse = `{
  "items": [
    {
      "name": "100i",
      "slug": "orig-100i",
      "manufacturer": { "name": "Origin Jumpworks", ... },
      ...
    }
  ],
  "meta": {
    "pagination": { "totalCount": 251, "currentPage": 1, "totalPages": 251, "perPage": 1 }
  }
}`;
</script>

<template>
  <PageHeader
    eyebrow="Developers"
    title="Build with FleetYards.net"
    lead="Ships, components, commodities, locations, hangars and fleets: the data that runs FleetYards.net, ready for your bot, tool, overlay or fleet site."
  >
    <template #actions>
      <Btn size="md" :to="{ name: 'api-v1-schema' }">
        <i class="fa-light fa-brackets-curly" aria-hidden="true"></i>
        <span>API reference</span>
      </Btn>
      <Btn variant="ghost" size="md" :to="{ name: 'api-auth-v1-guide' }">
        <i class="fa-light fa-shield-check" aria-hidden="true"></i>
        <span>OAuth guide</span>
      </Btn>
    </template>
  </PageHeader>

  <Panel variant="slim" data-test="docs-overview-facts">
    <PanelBody>
      <FactList :facts="facts" />
    </PanelBody>
  </Panel>

  <SectionHeading
    title="What you can build on"
    lead="Pick what fits your project. Everything here is free to use."
  />
  <div class="overview-products">
    <Panel
      v-for="product in products"
      :key="product.key"
      :outer-spacing="false"
      fill-height
      :class="{ 'overview-products__featured': product.featured }"
      :data-test="`docs-product-${product.key}`"
    >
      <PanelBody class="overview-products__body">
        <i
          :class="product.icon"
          class="overview-products__icon"
          aria-hidden="true"
        ></i>
        <Heading :level="HeadingLevelEnum.H3" :size="HeadingSizeEnum.XL" hero>
          {{ product.title }}
        </Heading>
        <BaseText no-spacing class="overview-products__text">
          {{ product.text }}
        </BaseText>
        <ul class="overview-products__topics">
          <li v-for="topic in product.topics" :key="topic">{{ topic }}</li>
        </ul>
        <Btn :to="product.to" variant="ghost">
          <span>{{ product.cta }}</span>
          <i class="fa-light fa-chevron-right" aria-hidden="true"></i>
        </Btn>
      </PanelBody>
    </Panel>
  </div>

  <SectionHeading
    title="Your first request"
    lead="No key, no sign-up. Every list answers with its items and where it stands in the pages."
  />
  <div class="overview-quickstart">
    <CodeExample :code="quickStart" language="bash" />
    <CodeExample :code="quickStartResponse" language="json" title="Response" />
  </div>

  <SectionHeading title="Before you ship" />
  <div class="overview-essentials">
    <router-link
      v-for="item in essentials"
      :key="item.key"
      :to="item.to"
      class="overview-essentials__link"
    >
      <i :class="item.icon" aria-hidden="true"></i>
      <span class="overview-essentials__title">{{ item.title }}</span>
      <span class="overview-essentials__text">{{ item.text }}</span>
    </router-link>
  </div>
</template>

<style lang="scss" scoped>
// Three columns with the API spanning two keeps the five cards in two full
// rows instead of leaving one alone on the second.
.overview-products {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(min(100%, 300px), 1fr));
  gap: 1.5rem;

  @media (min-width: 1024px) {
    grid-template-columns: repeat(3, minmax(0, 1fr));
  }
}

.overview-products__featured {
  @media (min-width: 1024px) {
    grid-column: span 2;
  }
}

.overview-products__body {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  gap: 0.75rem;
  height: 100%;
}

.overview-products__icon {
  font-size: 2rem;
  color: var(--color-primary);
}

.overview-products__text {
  flex-grow: 1;
}

.overview-products__topics {
  display: flex;
  flex-wrap: wrap;
  gap: 0.375rem;
  margin: 0;
  padding: 0;
  list-style: none;

  li {
    padding: 0.125rem 0.625rem;
    border: 1px solid var(--color-edge);
    border-radius: 999px;
    font-size: 12px;
    color: var(--color-text-dim);
  }
}

.overview-quickstart {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(min(100%, 360px), 1fr));
  gap: 0 1.5rem;
  align-items: start;
}

.overview-essentials {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(min(100%, 220px), 1fr));
  gap: 1rem;
}

.overview-essentials__link {
  display: grid;
  grid-template-columns: auto 1fr;
  gap: 0.25rem 0.875rem;
  padding: 1rem 1.25rem;
  background: var(--color-surface);
  border: 1px solid var(--color-edge);
  border-radius: 12px;
  color: inherit;
  text-decoration: none;
  transition: border-color 0.15s;

  &:hover,
  &:focus-visible {
    border-color: var(--color-primary);
  }

  i {
    grid-row: span 2;
    font-size: 1.25rem;
    padding-top: 0.125rem;
    color: var(--color-primary);
  }
}

.overview-essentials__title {
  font-family: "Orbitron", sans-serif;
  font-size: 0.9375rem;
  color: var(--color-lifted);
}

.overview-essentials__text {
  font-size: 13px;
  color: var(--color-text-dim);
}
</style>
