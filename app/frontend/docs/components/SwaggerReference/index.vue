<script lang="ts">
export default {
  name: "DocsSwaggerReference",
};
</script>

<script lang="ts" setup>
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
} from "@/docs/components/SwaggerReference/spec";

type Props = {
  schemaUrl: string;
  domId: string;
};

const props = defineProps<Props>();

const frontendEndpoint = window.FRONTEND_ENDPOINT;

const oasVersion = ref<string>();
const apiVersion = ref<string>();
const operationCount = ref<number>();

const { copy } = useCopy();

const prepareSpec = (spec: OpenApiSpec) => {
  oasVersion.value = spec.openapi;
  apiVersion.value = spec.info?.version;
  operationCount.value = countOperations(spec);

  // The committed schema names production's OAuth host; the docs have to
  // authorize against the host they are served next to.
  const securitySchemes = spec.components?.securitySchemes;
  const authorizationCode = securitySchemes?.Oauth2?.flows?.authorizationCode;
  if (authorizationCode) {
    authorizationCode.authorizationUrl = `${frontendEndpoint}/oauth/authorize`;
    authorizationCode.tokenUrl = `${frontendEndpoint}/oauth/token`;
  }
  if (securitySchemes?.OpenId) {
    securitySchemes.OpenId.openIdConnectUrl = `${frontendEndpoint}/.well-known/openid-configuration`;
  }

  // Swagger preselects the first server, which in the committed schema is the
  // development one.
  spec.servers = withSchemaServer(spec.servers, props.schemaUrl);

  return spec;
};

const SpecPlugin = () => ({
  statePlugins: {
    spec: {
      wrapActions: {
        updateJsonSpec:
          (oriAction: (spec: OpenApiSpec) => void) => (spec: OpenApiSpec) =>
            oriAction(prepareSpec(spec)),
      },
    },
  },
});

// Swagger UI windows a list of 150 rows or more and offsets it by the list's
// `offsetTop`, which it reads inside its own positioned section and so always
// gets as 0. Every row then renders as far below its place as the reference
// sits from the top of the page, leaving a blank band over the list. Reporting
// the list's real offset from the top of the document puts the rows back.
const fixVirtualListOffset = (root: HTMLElement) => {
  const patch = (element: Element) => {
    if (!(element instanceof HTMLElement)) return;
    if (Object.prototype.hasOwnProperty.call(element, "offsetTop")) return;

    Object.defineProperty(element, "offsetTop", {
      configurable: true,
      get: () => element.getBoundingClientRect().top + window.scrollY,
    });
  };

  const patchWithin = (node: Node) => {
    if (!(node instanceof Element)) return;
    if (node.matches(".operations-virtual")) patch(node);
    node.querySelectorAll(".operations-virtual").forEach(patch);
  };

  // React can turn an existing list into a windowed one by changing its class,
  // so class changes are watched as well as added nodes.
  const observer = new MutationObserver((records) => {
    records.forEach((record) => {
      if (record.type === "attributes") {
        patchWithin(record.target);
      } else {
        record.addedNodes.forEach(patchWithin);
      }
    });
  });
  observer.observe(root, {
    childList: true,
    subtree: true,
    attributes: true,
    attributeFilter: ["class"],
  });

  return observer;
};

const container = ref<HTMLElement>();
let observer: MutationObserver | undefined;

const loading = ref(true);
const failed = ref(false);

onMounted(async () => {
  if (container.value) {
    observer = fixVirtualListOffset(container.value);
  }

  const { SwaggerUIBundle } = await import("swagger-ui-dist");

  const swagger = SwaggerUIBundle({
    dom_id: `#${props.domId}`,
    url: props.schemaUrl,
    showCommonExtensions: true,
    filter: true,
    docExpansion: "none",
    tagsSorter: "alpha",
    defaultModelRendering: "model",
    defaultModelExpandDepth: 3,
    defaultModelsExpandDepth: 0,
    oauth2RedirectUrl: `${window.location.origin}/oauth2-redirect.html`,
    // The docs run on their own subdomain; the session cookie only goes along
    // to the API and the consent endpoints when credentials are included.
    withCredentials: true,
    plugins: [SpecPlugin],
    onComplete: () => {
      loading.value = false;
      failed.value = !operationCount.value;
    },
    // Swagger never completes when the schema request fails.
    responseInterceptor: (response: { url: string; ok: boolean }) => {
      if (response.url === props.schemaUrl && !response.ok) {
        loading.value = false;
        failed.value = true;
      }
      return response;
    },
  });

  swagger.initOAuth({
    usePkceWithAuthorizationCodeGrant: true,
  });
});

onBeforeUnmount(() => {
  observer?.disconnect();
});
</script>

<template>
  <Panel class="docs-swagger">
    <PanelBody>
      <div class="docs-swagger__toolbar">
        <div class="docs-swagger__schema">
          <span class="docs-swagger__label">Schema</span>
          <code class="docs-swagger__url">{{ schemaUrl }}</code>
        </div>
        <div class="docs-swagger__meta">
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
      <p v-if="failed" class="docs-swagger__failed">
        The schema could not be loaded. Reload the page, or open the YAML
        directly.
      </p>
      <div
        :id="domId"
        ref="container"
        class="docs-swagger__ui"
        :class="{ 'docs-swagger__ui--loading': loading }"
      />
    </PanelBody>
  </Panel>
</template>

<style lang="scss" scoped>
@import "@/shared/components/rowLabel";

.docs-swagger__toolbar {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  gap: 0.75rem 1.5rem;
  padding-bottom: 1rem;
  border-bottom: 1px solid var(--color-edge);
}

.docs-swagger__schema {
  display: flex;
  align-items: center;
  gap: 0.75rem;
  min-width: 0;
}

.docs-swagger__ui--loading {
  min-height: 12rem;
}

.docs-swagger__failed {
  margin: 1.5rem 0 0;
  color: var(--color-text-dim);
}

.docs-swagger__label {
  @include row-label;
  font-size: 10px;
}

.docs-swagger__url {
  font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
  font-size: 13px;
  color: var(--color-lifted);
  overflow-wrap: anywhere;
}

.docs-swagger__meta {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 0.5rem;
}
</style>

<!-- Swagger UI renders its own markup, which scoped styles cannot reach;
     every rule stays under this component's container. -->
<style lang="scss">
.docs-swagger__ui .swagger-ui {
  .information-container {
    display: none;
  }

  .wrapper {
    padding: 0;
    max-width: none;
  }

  .scheme-container {
    margin: 0;
    padding: 1rem 0;
    background: transparent;
    box-shadow: none;
  }

  .filter-container .operation-filter-input {
    width: 100%;
    margin: 0 0 1rem;
  }

  section h3,
  .opblock-tag {
    font-family: "Orbitron", sans-serif;
  }

  .opblock-tag {
    font-size: 1.125rem;

    > a,
    span {
      min-width: 0;
      overflow-wrap: anywhere;
    }
  }

  .opblock-summary-control {
    gap: 5px;

    .opblock-summary-description {
      flex-grow: 2;
      text-align: right;
    }
  }
}
</style>
