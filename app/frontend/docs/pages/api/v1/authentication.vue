<script lang="ts">
export default {
  name: "ApiAuthenticationPage",
};
</script>

<script lang="ts" setup>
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

const modes = [
  {
    key: "anonymous",
    icon: "fa-duotone fa-globe",
    title: "No authentication",
    text: "Ships, components, manufacturers, commodities, locations, public hangars and fleets: everything public is readable without a key or a sign-up.",
    facts: [
      { label: "Header", value: "none" },
      { label: "Limit", value: "5,000 / hour per IP" },
    ],
  },
  {
    key: "oauth",
    icon: "fa-duotone fa-key",
    title: "OAuth access token",
    text: "For your own app acting for a user: their hangar, fleets and profile, as far as the scopes they granted reach.",
    facts: [
      { label: "Header", value: "Authorization: Bearer" },
      { label: "Limit", value: "10,000 / hour per app and user" },
    ],
  },
  {
    key: "session",
    icon: "fa-duotone fa-browser",
    title: "Session cookie",
    text: "What the FleetYards.net site itself uses. It is tied to the site's own pages and not meant for other clients.",
    facts: [
      { label: "Header", value: "Cookie" },
      { label: "Limit", value: "10,000 / hour per user" },
    ],
  },
];

const anonymousExample = `curl ${apiEndpoint}/models/orig-100i`;

const bearerExample = `curl ${apiEndpoint}/hangar \\
  -H "Authorization: Bearer <access token>"`;

const unauthorizedExample = `HTTP/1.1 401 Unauthorized
Content-Type: application/json

{
  "code": "unauthorized",
  "message": "The access token is invalid"
}`;

const insufficientScopeExample = `HTTP/1.1 403 Forbidden
Content-Type: application/json
WWW-Authenticate: Bearer realm="FleetYards", error="insufficient_scope", error_description="Access to this resource requires scope fleet fleet:read."

{
  "code": "insufficient_scope",
  "message": "Access to this resource requires scope \\"fleet fleet:read\\"."
}`;
</script>

<template>
  <PageHeader
    eyebrow="API v1"
    title="Authentication"
    lead="Most of the API is open. A token is only needed for what belongs to a user, and then it is an OAuth access token the user granted your app."
  />

  <div class="auth-modes">
    <Panel
      v-for="mode in modes"
      :key="mode.key"
      variant="slim"
      :outer-spacing="false"
      fill-height
    >
      <PanelBody class="auth-modes__body">
        <i :class="mode.icon" class="auth-modes__icon" aria-hidden="true"></i>
        <Heading :level="HeadingLevelEnum.H3" :size="HeadingSizeEnum.XL" hero>
          {{ mode.title }}
        </Heading>
        <BaseText no-spacing class="auth-modes__text">{{ mode.text }}</BaseText>
        <FactList :facts="mode.facts" />
      </PanelBody>
    </Panel>
  </div>

  <SectionHeading
    title="Public data"
    lead="Send the request as it is. Responses are JSON with camelCase keys."
  />
  <CodeExample :code="anonymousExample" language="bash" />

  <SectionHeading
    title="Acting for a user"
    lead="Send the access token in the Authorization header. Each endpoint lists the scopes it accepts in the reference; a token needs one of them."
  />
  <CodeExample :code="bearerExample" language="bash" />

  <Panel variant="slim">
    <PanelBody class="auth-guide-teaser">
      <div>
        <Heading :level="HeadingLevelEnum.H3" :size="HeadingSizeEnum.XL" hero>
          Getting a token
        </Heading>
        <BaseText no-spacing muted>
          Register an application, send the user through the Authorization Code
          flow with PKCE and exchange the code for a token. The guide walks
          through it and lists every scope.
        </BaseText>
      </div>
      <Btn :to="{ name: 'api-auth-v1-guide' }">
        <span>OAuth guide</span>
        <i class="fa-light fa-chevron-right" aria-hidden="true"></i>
      </Btn>
    </PanelBody>
  </Panel>

  <SectionHeading
    title="When a token is refused"
    lead="A missing, expired or revoked token is answered with 401. A token without a scope the endpoint accepts gets 403 with the code insufficient_scope, and the message names the scopes it needs: refreshing will not add them, so ask the user to authorize again. A token that is fine but whose user may not touch the record also gets 403."
  />
  <CodeExample :code="unauthorizedExample" language="http" />
  <CodeExample :code="insufficientScopeExample" language="http" />
</template>

<style lang="scss" scoped>
.auth-modes {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(min(100%, 280px), 1fr));
  gap: 1.5rem;
}

.auth-modes__body {
  display: flex;
  flex-direction: column;
  gap: 0.75rem;
  height: 100%;
}

.auth-modes__icon {
  font-size: 1.75rem;
  color: var(--color-primary);
}

.auth-modes__text {
  flex-grow: 1;
}

.auth-guide-teaser {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  gap: 1rem 2rem;

  > div {
    flex: 1 1 420px;
    display: flex;
    flex-direction: column;
    gap: 0.5rem;
  }
}
</style>
