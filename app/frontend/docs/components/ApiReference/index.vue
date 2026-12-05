<script lang="ts">
export default {
  name: "DocsApiReference",
};
</script>

<script lang="ts" setup>
import type { Component } from "vue";
import type { ApiReferenceConfiguration } from "@scalar/api-reference";
import { parse } from "yaml";
import Panel from "@/shared/components/base/Panel/index.vue";
import PanelBody from "@/shared/components/base/Panel/Body/index.vue";
import Btn from "@/shared/components/base/Btn/index.vue";
import BasePill from "@/shared/components/base/Pill/index.vue";
import { PillVariantsEnum } from "@/shared/components/base/Pill/types";
import Loader from "@/shared/components/Loader/index.vue";
import { useCopy } from "@/docs/composables/useCopy";
import {
  countOperations,
  withSchemaServer,
  type OpenApiSpec,
} from "@/docs/components/ApiReference/spec";

type Props = {
  schemaUrl: string;
};

const props = defineProps<Props>();

const frontendEndpoint = window.FRONTEND_ENDPOINT;

const spec = shallowRef<OpenApiSpec>();
const reference = shallowRef<Component>();
const failed = ref(false);
const loading = computed(
  () => !failed.value && !(spec.value && reference.value),
);

const oasVersion = computed(() => spec.value?.openapi);
const apiVersion = computed(() => spec.value?.info?.version);
const operationCount = computed(() =>
  spec.value ? countOperations(spec.value) : undefined,
);

const { copy } = useCopy();

const prepareSpec = (document: OpenApiSpec) => {
  // The committed schema names production's OAuth host; the docs have to
  // authorize against the host they are served next to.
  const securitySchemes = document.components?.securitySchemes;
  const authorizationCode = securitySchemes?.Oauth2?.flows?.authorizationCode;
  if (authorizationCode) {
    authorizationCode.authorizationUrl = `${frontendEndpoint}/oauth/authorize`;
    authorizationCode.tokenUrl = `${frontendEndpoint}/oauth/token`;
    Object.assign(authorizationCode, { "x-usePkce": "SHA-256" });
  }
  if (securitySchemes?.OpenId) {
    securitySchemes.OpenId.openIdConnectUrl = `${frontendEndpoint}/.well-known/openid-configuration`;
  }

  // The first server is preselected, which in the committed schema is the
  // development one.
  document.servers = withSchemaServer(document.servers, props.schemaUrl);

  return document;
};

const loadSpec = async () => {
  const response = await fetch(props.schemaUrl);
  if (!response.ok) throw new Error(`${response.status}`);

  return prepareSpec(parse(await response.text()) as OpenApiSpec);
};

// The renderer is large, so it loads with the reference instead of with the
// docs, and the page header shows while it does.
const loadReference = async () => {
  const [{ ApiReference }] = await Promise.all([
    import("@scalar/api-reference"),
    import("@scalar/api-reference/style.css"),
  ]);

  return markRaw(ApiReference);
};

onMounted(async () => {
  try {
    [spec.value, reference.value] = await Promise.all([
      loadSpec(),
      loadReference(),
    ]);
  } catch {
    failed.value = true;
  }
});

// The docs run on their own subdomain; the session cookie only goes along to
// the API and the consent endpoints when credentials are included.
const fetchWithCredentials: typeof fetch = (input, init) =>
  fetch(input instanceof Request ? new Request(input) : input, {
    ...init,
    credentials: "include",
  });

// The docs' global typography is unlayered and so beats the reference's own
// layered styles; reverting it inside the reference leaves those in charge.
const customCss = `
.scalar-app :is(h1, h2, h3, h4, h5, h6, p, a) {
  font-family: revert-layer;
  font-size: revert-layer;
  font-weight: revert-layer;
  line-height: revert-layer;
  margin: revert-layer;
  color: revert-layer;
  text-transform: revert-layer;
  letter-spacing: revert-layer;
}

.dark-mode {
  --scalar-background-1: var(--color-gray-black);
  --scalar-background-2: var(--color-surface);
  --scalar-background-3: var(--color-field);
  --scalar-border-color: var(--color-edge);
  --scalar-color-1: var(--color-lifted);
  --scalar-color-2: var(--color-text);
  --scalar-color-3: var(--color-text-dim);
  --scalar-color-accent: var(--color-primary);
  --scalar-font: "Open Sans", sans-serif;
}
`;

const configuration = computed<Partial<ApiReferenceConfiguration>>(() => ({
  content: spec.value as Record<string, unknown> | undefined,
  customFetch: fetchWithCredentials,
  customCss,
  telemetry: false,
  withDefaultFonts: false,
  hideClientButton: true,
  showDeveloperTools: "never",
  documentDownloadType: "none",
  forceDarkModeState: "dark",
  hideDarkModeToggle: true,
  tagsSorter: "alpha",
  defaultHttpClient: { targetKey: "shell", clientKey: "curl" },
  oauth2RedirectUri: `${window.location.origin}/oauth2-redirect.html`,
  persistAuth: false,
  agent: { disabled: true },
}));
</script>

<template>
  <Panel class="docs-reference">
    <PanelBody>
      <div class="docs-reference__toolbar">
        <div class="docs-reference__schema">
          <span class="docs-reference__label">Schema</span>
          <code class="docs-reference__url">{{ schemaUrl }}</code>
        </div>
        <div class="docs-reference__meta">
          <BasePill v-if="apiVersion" :variant="PillVariantsEnum.NEUTRAL">
            {{ apiVersion }}
          </BasePill>
          <BasePill v-if="oasVersion" :variant="PillVariantsEnum.SUCCESS">
            OpenAPI {{ oasVersion }}
          </BasePill>
          <BasePill v-if="operationCount" :variant="PillVariantsEnum.NEUTRAL">
            {{ operationCount }} operations
          </BasePill>
          <Btn variant="ghost" size="sm" @click="copy(schemaUrl)">
            <i class="fa-light fa-copy" aria-hidden="true"></i>
            <span>Copy URL</span>
          </Btn>
          <Btn variant="ghost" size="sm" :href="schemaUrl">
            <i class="fa-light fa-download" aria-hidden="true"></i>
            <span>YAML</span>
          </Btn>
        </div>
      </div>
      <Loader :loading="loading" relative />
      <p v-if="failed" class="docs-reference__failed">
        The schema could not be loaded. Reload the page, or open the YAML
        directly.
      </p>
      <div
        class="docs-reference__ui"
        :class="{ 'docs-reference__ui--loading': loading }"
      >
        <component
          :is="reference"
          v-if="reference && spec"
          :configuration="configuration"
        />
      </div>
    </PanelBody>
  </Panel>
</template>

<style lang="scss" scoped>
@import "@/shared/components/rowLabel";

.docs-reference__toolbar {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  gap: 0.75rem 1.5rem;
  padding-bottom: 1rem;
  border-bottom: 1px solid var(--color-edge);
}

.docs-reference__schema {
  display: flex;
  align-items: center;
  gap: 0.75rem;
  min-width: 0;
}

.docs-reference__ui {
  margin-top: 1rem;
}

.docs-reference__ui--loading {
  min-height: 12rem;
}

.docs-reference__failed {
  margin: 1.5rem 0 0;
  color: var(--color-text-dim);
}

.docs-reference__label {
  @include row-label;
  font-size: 10px;
}

.docs-reference__url {
  font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
  font-size: 13px;
  color: var(--color-lifted);
  overflow-wrap: anywhere;
}

.docs-reference__meta {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 0.5rem;
}
</style>
