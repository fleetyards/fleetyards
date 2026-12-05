<script lang="ts">
export default {
  name: "AuthApiGuidePage",
};
</script>

<script lang="ts" setup>
import Panel from "@/shared/components/base/Panel/index.vue";
import PanelBody from "@/shared/components/base/Panel/Body/index.vue";
import BaseText from "@/shared/components/base/Text/index.vue";
import BaseTable from "@/shared/components/base/Table/index.vue";
import type { BaseTableCol } from "@/shared/components/base/Table/types";
import BasePill from "@/shared/components/base/Pill/index.vue";
import { PillVariantsEnum } from "@/shared/components/base/Pill/types";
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
import { OAUTH_SCOPES, type OauthScope } from "@/docs/data/scopes";

const frontendEndpoint = window.FRONTEND_ENDPOINT;
const oauthEndpoint = window.OAUTH_ENDPOINT;
const apiEndpoint = window.API_ENDPOINT;

const endpoints = [
  { label: "Authorize", value: `${oauthEndpoint}/authorize`, mono: true },
  { label: "Token", value: `${oauthEndpoint}/token`, mono: true },
  { label: "Revoke", value: `${oauthEndpoint}/revoke`, mono: true },
  { label: "Introspect", value: `${oauthEndpoint}/introspect`, mono: true },
  { label: "User info", value: `${oauthEndpoint}/userinfo`, mono: true },
  {
    label: "Discovery",
    value: `${frontendEndpoint}/.well-known/openid-configuration`,
    mono: true,
  },
];

const steps = [
  {
    title: "Register your app",
    text: "Add it under OAuth applications in your account settings, with its redirect URIs and the scopes it needs. An admin reviews every new app before it can sign anyone in; changing its redirect URIs or scopes later sends it back to review.",
  },
  {
    title: "Send the user to authorize",
    text: "Open the authorize endpoint with a fresh PKCE challenge and a state. The user signs in, sees what your app asks for and agrees.",
  },
  {
    title: "Exchange the code",
    text: "FleetYards.net redirects back with a code. Post it to the token endpoint together with the PKCE verifier.",
  },
  {
    title: "Call the API",
    text: "Send the access token as a Bearer token. It lasts two hours; use the refresh token for a new one.",
  },
];

const authorizeExample = `${oauthEndpoint}/authorize
  ?response_type=code
  &client_id=<client id>
  &redirect_uri=https://example.com/callback
  &scope=public profile:read hangar:read
  &state=<random string>
  &code_challenge=<base64url(sha256(code_verifier))>
  &code_challenge_method=S256`;

const tokenExample = `curl -X POST ${oauthEndpoint}/token \\
  -d grant_type=authorization_code \\
  -d code=<code from the redirect> \\
  -d redirect_uri=https://example.com/callback \\
  -d client_id=<client id> \\
  -d code_verifier=<code verifier>`;

const tokenResponse = `{
  "access_token": "…",
  "token_type": "Bearer",
  "expires_in": 7200,
  "refresh_token": "…",
  "scope": "public profile:read hangar:read",
  "created_at": 1764964800
}`;

const refreshExample = `curl -X POST ${oauthEndpoint}/token \\
  -d grant_type=refresh_token \\
  -d refresh_token=<refresh token> \\
  -d client_id=<client id>`;

const apiExample = `curl ${apiEndpoint}/hangar \\
  -H "Authorization: Bearer <access token>"`;

const clientTypes = [
  {
    key: "confidential",
    icon: "fa-duotone fa-server",
    title: "Confidential",
    text: "A server that can keep a secret. It authenticates at the token endpoint with its client secret, as Basic auth or in the body. PKCE is recommended on top.",
  },
  {
    key: "public",
    icon: "fa-duotone fa-display",
    title: "Public",
    text: "A desktop, mobile or browser app, which cannot hide a secret. It has none, and PKCE is required: the verifier is what stops an intercepted code from being used.",
  },
];

const scopeColumns: BaseTableCol<OauthScope>[] = [
  { name: "name", label: "Scope", width: "220px" },
  { name: "label", label: "Shown to the user", width: "30%" },
  { name: "description", label: "Grants" },
];
</script>

<template>
  <PageHeader
    eyebrow="Auth API v1"
    title="OAuth & OpenID Connect"
    lead="Let people sign in with their FleetYards.net account and use the API on their behalf. FleetYards.net is a standard OAuth 2 and OpenID Connect provider using the Authorization Code flow with PKCE."
  >
    <template #actions>
      <Btn
        variant="ghost"
        size="md"
        :href="`${frontendEndpoint}/settings/oauth-applications/`"
      >
        <i class="fa-light fa-plus" aria-hidden="true"></i>
        <span>Register an app</span>
      </Btn>
      <Btn variant="ghost" size="md" :to="{ name: 'api-auth-v1-schema' }">
        <i class="fa-light fa-brackets-curly" aria-hidden="true"></i>
        <span>Reference</span>
      </Btn>
    </template>
  </PageHeader>

  <ol class="oauth-steps">
    <li
      v-for="(step, index) in steps"
      :key="step.title"
      class="oauth-steps__item"
    >
      <span class="oauth-steps__number">{{ index + 1 }}</span>
      <div class="oauth-steps__content">
        <Heading :level="HeadingLevelEnum.H3" :size="HeadingSizeEnum.LG" hero>
          {{ step.title }}
        </Heading>
        <BaseText no-spacing muted>{{ step.text }}</BaseText>
      </div>
    </li>
  </ol>

  <SectionHeading
    title="Endpoints"
    lead="Libraries that speak OpenID Connect only need the discovery URL."
  />
  <Panel variant="slim">
    <PanelBody>
      <FactList :facts="endpoints" rows />
    </PanelBody>
  </Panel>

  <SectionHeading
    title="1. Authorize"
    lead="Generate a random code verifier, keep it, and send its SHA-256 hash as the challenge. The state comes back unchanged; check it to tie the answer to the request."
  />
  <CodeExample
    :code="authorizeExample"
    language="plaintext"
    title="Authorize URL"
  />

  <SectionHeading
    title="2. Exchange the code"
    lead="The redirect carries code and state. A code works once and expires after ten minutes."
  />
  <CodeExample :code="tokenExample" language="bash" />
  <CodeExample :code="tokenResponse" language="json" title="Response" />

  <SectionHeading
    title="3. Use and refresh the token"
    lead="Send the access token with every API call. When it expires, trade the refresh token for a new pair and keep the new refresh token for next time."
  />
  <CodeExample :code="apiExample" language="bash" />
  <CodeExample :code="refreshExample" language="bash" title="Refresh" />

  <SectionHeading title="Client types" />
  <div class="oauth-clients">
    <Panel
      v-for="client in clientTypes"
      :key="client.key"
      variant="slim"
      :outer-spacing="false"
    >
      <PanelBody class="oauth-clients__body">
        <i
          :class="client.icon"
          class="oauth-clients__icon"
          aria-hidden="true"
        ></i>
        <div>
          <Heading :level="HeadingLevelEnum.H3" :size="HeadingSizeEnum.XL" hero>
            {{ client.title }}
          </Heading>
          <BaseText no-spacing>{{ client.text }}</BaseText>
        </div>
      </PanelBody>
    </Panel>
  </div>
  <BaseText muted class="oauth-note">
    Desktop apps can receive the code on a loopback listener: register
    <code>http://127.0.0.1/callback</code> and redirect to it on any port, as
    RFC 8252 describes. Apart from loopback addresses, a redirect URI over plain
    http is refused.
  </BaseText>

  <SectionHeading
    title="Scopes"
    lead="Ask for the least your app needs; the consent screen lists every scope. public and profile:read are granted when no scope is asked for."
  />
  <BaseTable
    :records="OAUTH_SCOPES"
    :columns="scopeColumns"
    primary-key="name"
    data-test="oauth-scopes"
  >
    <template #col-name="{ record }">
      <span class="oauth-scope">
        <code>{{ record.name }}</code>
        <BasePill v-if="record.default" :variant="PillVariantsEnum.NEUTRAL">
          default
        </BasePill>
      </span>
    </template>
  </BaseTable>

  <SectionHeading
    title="OpenID Connect"
    lead="Add the openid scope to sign people in. The token response then carries an ID token signed with RS256, whose sub identifies the user, stays the same for your app and differs between apps; the keys are published at the discovery document's jwks_uri. The user info endpoint answers for the same token."
  />
</template>

<style lang="scss" scoped>
.oauth-steps {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(min(100%, 220px), 1fr));
  gap: 1.5rem;
  margin: 0;
  padding: 0;
  list-style: none;
  counter-reset: none;
}

.oauth-steps__item {
  display: flex;
  flex-direction: column;
  gap: 0.75rem;
  padding: 1.25rem;
  background: var(--color-surface);
  border: 1px solid var(--color-edge);
  border-radius: 12px;
}

.oauth-steps__number {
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

.oauth-steps__content {
  display: flex;
  flex-direction: column;
  gap: 0.5rem;
}

.oauth-clients {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(min(100%, 320px), 1fr));
  gap: 1.5rem;
  margin-bottom: 1rem;
}

.oauth-clients__body {
  display: flex;
  gap: 1rem;
  align-items: flex-start;

  > div {
    display: flex;
    flex-direction: column;
    gap: 0.5rem;
  }
}

.oauth-clients__icon {
  font-size: 1.75rem;
  color: var(--color-primary);
  padding-top: 0.25rem;
}

.oauth-note {
  max-width: 760px;

  code {
    font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
    font-size: 13px;
  }
}

.oauth-scope {
  display: inline-flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 0.5rem;

  code {
    font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
    font-size: 13px;
    font-weight: 600;
    color: var(--color-lifted);
  }
}
</style>
