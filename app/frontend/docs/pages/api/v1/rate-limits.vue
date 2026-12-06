<script lang="ts">
export default {
  name: "ApiRateLimitsPage",
};
</script>

<script lang="ts" setup>
import Panel from "@/shared/components/base/Panel/index.vue";
import PanelBody from "@/shared/components/base/Panel/Body/index.vue";
import BaseText from "@/shared/components/base/Text/index.vue";
import BaseTable from "@/shared/components/base/Table/index.vue";
import type { BaseTableCol } from "@/shared/components/base/Table/types";
import PageHeader from "@/docs/components/PageHeader/index.vue";
import SectionHeading from "@/docs/components/SectionHeading/index.vue";
import CodeExample from "@/docs/components/CodeExample/index.vue";

interface Budget {
  key: string;
  label: string;
  limit: string;
  countedBy: string;
  icon: string;
}

const budgets: Budget[] = [
  {
    key: "anonymous",
    label: "Without a token",
    limit: "5,000",
    countedBy: "per IP address",
    icon: "fa-duotone fa-globe",
  },
  {
    key: "oauth",
    label: "With an OAuth token",
    limit: "10,000",
    countedBy: "per app and user",
    icon: "fa-duotone fa-key",
  },
  {
    key: "files",
    label: "Images and files",
    limit: "20,000",
    countedBy: "per IP address",
    icon: "fa-duotone fa-image",
  },
];

interface EndpointLimit {
  endpoint: string;
  limit: string;
  why: string;
}

const endpointLimits: EndpointLimit[] = [
  {
    endpoint: "POST /v1/hangar/game-sync",
    limit: "120 / hour",
    why: "A client uploads after each flight, so a few calls an hour are normal.",
  },
  {
    endpoint: "POST /v1/feedback",
    limit: "20 / hour",
    why: "Every message reaches a person.",
  },
  {
    endpoint: "POST /v1/oauth-applications",
    limit: "5 / hour",
    why: "Registering an app is a one-off, reviewed by hand.",
  },
];

const endpointColumns: BaseTableCol<EndpointLimit>[] = [
  { name: "endpoint", label: "Endpoint", width: "34%" },
  { name: "limit", label: "Limit", width: "14%" },
  { name: "why", label: "Why" },
];

const headersExample = `HTTP/1.1 200 OK
X-RateLimit-Limit: 5000
X-RateLimit-Remaining: 4988
X-RateLimit-Reset: 2026-12-05T21:00:00+01:00`;

const throttledExample = `HTTP/1.1 429 Too Many Requests
Retry-After: 1260
X-RateLimit-Limit: 5000
X-RateLimit-Remaining: 0
X-RateLimit-Reset: 2026-12-05T21:00:00+01:00

{
  "code": "rate_limit.exceeded",
  "message": "API rate limit exceeded for 203.0.113.7"
}`;
</script>

<template>
  <PageHeader
    eyebrow="API v1"
    title="Rate Limits"
    lead="Every budget is a fixed hourly window that starts over on the hour. The limits are generous for apps that cache, and stop a runaway loop before it hurts anyone else."
  />

  <div class="rate-budgets">
    <Panel
      v-for="budget in budgets"
      :key="budget.key"
      variant="slim"
      :outer-spacing="false"
      :data-test="`rate-budget-${budget.key}`"
    >
      <PanelBody class="rate-budgets__body">
        <i
          :class="budget.icon"
          class="rate-budgets__icon"
          aria-hidden="true"
        ></i>
        <div class="rate-budgets__label">{{ budget.label }}</div>
        <div class="rate-budgets__limit">
          {{ budget.limit }}<span> / hour</span>
        </div>
        <div class="rate-budgets__counted">{{ budget.countedBy }}</div>
      </PanelBody>
    </Panel>
  </div>

  <BaseText muted class="rate-note">
    An app's calls with a user's token are counted apart from that user's own
    browsing on FleetYards.net, so an app that polls hard spends its own budget
    and never locks the user out of the site. Image and file links redirect to
    the storage CDN and have their own budget, so a page full of ship images
    does not eat into the API's.
  </BaseText>

  <SectionHeading
    title="Reading your budget"
    lead="Every API response says how much of the hour's budget is left. The headers are exposed to browsers, so a web app can read them as well."
  />
  <CodeExample :code="headersExample" language="http" />

  <SectionHeading
    title="When the budget runs out"
    lead="The API answers 429 until the window resets. Retry-After gives the seconds to wait; wait at least that long rather than retrying in a loop."
  />
  <CodeExample :code="throttledExample" language="http" />

  <SectionHeading
    title="Tighter limits"
    lead="A few endpoints that write on someone's behalf have a budget of their own on top of the hourly one."
  />
  <BaseTable
    :records="endpointLimits"
    :columns="endpointColumns"
    primary-key="endpoint"
    data-test="rate-endpoint-limits"
  >
    <template #col-endpoint="{ record }">
      <code class="rate-endpoint">{{ record.endpoint }}</code>
    </template>
  </BaseTable>

  <SectionHeading title="Staying well inside" />
  <ul class="rate-tips">
    <li>
      Cache what changes rarely. Ship, component and location data moves with
      game patches, not by the minute.
    </li>
    <li>
      Ask for bigger pages instead of more of them: most lists take
      <code>perPage</code> up to their maximum.
    </li>
    <li>
      Watch <code>X-RateLimit-Remaining</code> and slow down before it reaches
      zero instead of waiting for a 429.
    </li>
    <li>
      Send a user's token when acting for them. It gives your app a bigger
      budget of its own instead of sharing one with everything behind the same
      address.
    </li>
  </ul>
</template>

<style lang="scss" scoped>
@import "@/shared/components/rowLabel";

.rate-budgets {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(min(100%, 220px), 1fr));
  gap: 1.5rem;
  margin-bottom: 1.5rem;
}

.rate-budgets__body {
  display: flex;
  flex-direction: column;
  gap: 0.25rem;
}

.rate-budgets__icon {
  font-size: 1.5rem;
  color: var(--color-primary);
  margin-bottom: 0.5rem;
}

.rate-budgets__label {
  @include row-label;
  font-size: 10px;
}

.rate-budgets__limit {
  font-family: "Orbitron", sans-serif;
  font-size: 2rem;
  line-height: 1.2;
  color: var(--color-lifted);

  span {
    font-size: 0.875rem;
    color: var(--color-text-dim);
  }
}

.rate-budgets__counted {
  color: var(--color-text-dim);
  font-size: 13px;
}

.rate-note {
  max-width: 760px;
}

.rate-endpoint,
.rate-tips code {
  font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
  font-size: 13px;
}

.rate-endpoint {
  color: var(--color-lifted);
}

.rate-tips {
  max-width: 760px;
  padding-left: 1.25rem;
  list-style: disc;

  li + li {
    margin-top: 0.5rem;
  }
}
</style>
