<script lang="ts">
export default {
  name: "DocsApiReference",
};
</script>

<script lang="ts" setup>
import { parse } from "yaml";
import Panel from "@/shared/components/base/Panel/index.vue";
import PanelBody from "@/shared/components/base/Panel/Body/index.vue";
import { PanelVariantsEnum } from "@/shared/components/base/Panel/types";
import Btn from "@/shared/components/base/Btn/index.vue";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import Loader from "@/shared/components/Loader/index.vue";
import ApiGroup from "@/docs/components/ApiReference/Group/index.vue";
import ApiAuthorize from "@/docs/components/ApiReference/Authorize/index.vue";
import { useCopy } from "@/docs/composables/useCopy";
import { referenceContextKey } from "@/docs/components/ApiReference/context";
import {
  buildCatalogue,
  filterCatalogue,
  withSchemaServer,
  type OpenApiSpec,
} from "@/docs/components/ApiReference/spec";

type Props = {
  schemaUrl: string;
};

const props = defineProps<Props>();

const frontendEndpoint = window.FRONTEND_ENDPOINT;

const spec = shallowRef<OpenApiSpec>();
const failed = ref(false);
const loading = computed(() => !failed.value && !spec.value);

const { copy } = useCopy();

// The committed schema names production's OAuth host; the docs have to
// authorize against the host they are served next to.
const oauthFlow = computed(() => {
  const flow = Object.values(spec.value?.components?.securitySchemes || {})
    .filter((scheme) => scheme.type === "oauth2")
    .map((scheme) => scheme.flows?.authorizationCode)
    .find(Boolean);
  if (!flow) return undefined;

  return {
    authorizationUrl: `${frontendEndpoint}/oauth/authorize`,
    tokenUrl: `${frontendEndpoint}/oauth/token`,
    scopes: flow.scopes || {},
  };
});

// The first listed server is the development one; requests go to the
// environment the schema was loaded from instead.
const server = computed(
  () =>
    withSchemaServer(spec.value?.servers, props.schemaUrl)?.[0]?.url ||
    props.schemaUrl.replace(/\/[^/]*$/, ""),
);

const token = ref("");

provide(referenceContextKey, {
  get spec() {
    return spec.value as OpenApiSpec;
  },
  get server() {
    return server.value;
  },
  token,
});

const catalogue = computed(() =>
  spec.value ? buildCatalogue(spec.value) : [],
);

const groupCount = computed(() =>
  catalogue.value.reduce((count, area) => count + area.groups.length, 0),
);

const operationCount = computed(() =>
  catalogue.value.reduce(
    (count, area) =>
      count +
      area.groups.reduce((sum, group) => sum + group.operations.length, 0),
    0,
  ),
);

const query = ref("");
const searching = computed(() => !!query.value.trim());
const visible = computed(() => filterCatalogue(catalogue.value, query.value));
const matchCount = computed(() =>
  visible.value.reduce(
    (count, area) =>
      count +
      area.groups.reduce((sum, group) => sum + group.operations.length, 0),
    0,
  ),
);

const openGroups = ref(new Set<string>());
const openOperations = ref(new Set<string>());

const toggle = (set: Set<string>, key: string, force?: boolean) => {
  const next = new Set(set);
  if (force ?? !next.has(key)) next.add(key);
  else next.delete(key);
  return next;
};

const toggleGroup = (tag: string) => {
  openGroups.value = toggle(openGroups.value, tag);
};

const scrollTo = async (id: string) => {
  await nextTick();
  document
    .getElementById(id)
    ?.scrollIntoView({ behavior: "smooth", block: "start" });
};

const showGroup = (tag: string, slug: string) => {
  query.value = "";
  openGroups.value = toggle(openGroups.value, tag, true);
  window.history.replaceState(window.history.state, "", `#group-${slug}`);
  void scrollTo(`group-${slug}`);
};

const toggleOperation = (id: string) => {
  openOperations.value = toggle(openOperations.value, id);
  if (openOperations.value.has(id)) {
    window.history.replaceState(window.history.state, "", `#${id}`);
  }
};

// A link to a group or an endpoint opens it, and the group an endpoint is in.
const openFromHash = () => {
  const id = decodeURIComponent(window.location.hash.slice(1));
  if (!id) return;

  const groups = catalogue.value.flatMap((area) => area.groups);
  const linked = groups.find((entry) => `group-${entry.slug}` === id);
  if (linked) {
    showGroup(linked.tag, linked.slug);
    return;
  }

  const group = groups.find((entry) =>
    entry.operations.some((operation) => operation.id === id),
  );
  if (!group) return;

  openGroups.value = toggle(openGroups.value, group.tag, true);
  openOperations.value = toggle(openOperations.value, id, true);
  void scrollTo(id);
};

const searchId = "api-reference-search";

const focusSearch = (event: KeyboardEvent) => {
  if (event.key.toLowerCase() !== "k" || !(event.metaKey || event.ctrlKey)) {
    return;
  }
  event.preventDefault();
  document.getElementById(searchId)?.focus();
};

onMounted(async () => {
  window.addEventListener("keydown", focusSearch);

  try {
    const response = await fetch(props.schemaUrl);
    if (!response.ok) throw new Error(`${response.status}`);
    spec.value = parse(await response.text()) as OpenApiSpec;
    const [only, ...others] = catalogue.value.flatMap((area) => area.groups);
    if (only && !others.length) {
      openGroups.value = toggle(openGroups.value, only.tag, true);
    }
    openFromHash();
  } catch {
    failed.value = true;
  }
});

onBeforeUnmount(() => {
  window.removeEventListener("keydown", focusSearch);
});
</script>

<template>
  <div class="docs-reference">
    <Panel :variant="PanelVariantsEnum.SLIM" :outer-spacing="false">
      <PanelBody class="docs-reference__toolbar">
        <div class="docs-reference__facts">
          <div class="docs-reference__fact">
            <span class="docs-reference__label">Server</span>
            <code class="docs-reference__mono">{{ server }}</code>
          </div>
          <div v-if="spec" class="docs-reference__fact">
            <span class="docs-reference__label">Schema</span>
            <span class="docs-reference__value">
              OpenAPI {{ spec.openapi }} · {{ operationCount }} endpoints ·
              {{ groupCount }} {{ groupCount === 1 ? "group" : "groups" }}
            </span>
          </div>
          <div class="docs-reference__links">
            <Btn variant="ghost" size="md" @click="copy(schemaUrl)">
              <i class="fa-light fa-copy" aria-hidden="true"></i>
              <span>Copy URL</span>
            </Btn>
            <Btn variant="ghost" size="md" :href="schemaUrl">
              <i class="fa-light fa-download" aria-hidden="true"></i>
              <span>YAML</span>
            </Btn>
          </div>
        </div>
        <ApiAuthorize
          v-if="oauthFlow"
          v-model="token"
          :authorization-url="oauthFlow.authorizationUrl"
          :token-url="oauthFlow.tokenUrl"
          :scopes="oauthFlow.scopes"
          class="docs-reference__authorize"
        />
      </PanelBody>
    </Panel>

    <Loader :loading="loading" relative />
    <p v-if="failed" class="docs-reference__failed">
      The schema could not be loaded. Reload the page, or open the YAML
      directly.
    </p>

    <div v-if="spec" class="docs-reference__layout">
      <Panel
        :variant="PanelVariantsEnum.SLIM"
        :outer-spacing="false"
        class="docs-reference__index"
      >
        <PanelBody class="docs-reference__index-body">
          <FormInput
            :id="searchId"
            v-model="query"
            name="apiReferenceSearch"
            label="Search endpoints"
            no-label
            placeholder="Search endpoints   ⌘K"
            aria-keyshortcuts="Meta+K Control+K"
            clearable
            data-test="api-reference-search"
          />
          <p v-if="searching" class="docs-reference__matches" role="status">
            {{ matchCount }} {{ matchCount === 1 ? "match" : "matches" }}
          </p>
          <nav class="docs-reference__nav" aria-label="Groups">
            <div
              v-for="area in visible"
              :key="area.name"
              class="docs-reference__area"
            >
              <span v-if="visible.length > 1" class="docs-reference__label">
                {{ area.name }}
              </span>
              <a
                v-for="group in area.groups"
                :key="group.tag"
                :href="`#group-${group.slug}`"
                class="docs-reference__nav-link"
                :class="{
                  'docs-reference__nav-link--open': openGroups.has(group.tag),
                }"
                @click.prevent="showGroup(group.tag, group.slug)"
              >
                <span>{{ group.tag }}</span>
                <span class="docs-reference__count">
                  {{ group.operations.length }}
                </span>
              </a>
            </div>
          </nav>
        </PanelBody>
      </Panel>

      <div class="docs-reference__groups">
        <section
          v-for="area in visible"
          :key="area.name"
          class="docs-reference__section"
        >
          <h2 v-if="visible.length > 1" class="docs-reference__label">
            {{ area.name }}
          </h2>
          <ApiGroup
            v-for="group in area.groups"
            :key="group.tag"
            :group="group"
            :open="searching || openGroups.has(group.tag)"
            :open-operations="openOperations"
            @toggle="toggleGroup(group.tag)"
            @toggle-operation="toggleOperation"
          />
        </section>
        <p v-if="!visible.length" class="docs-reference__failed">
          No endpoint matches “{{ query }}”.
        </p>
      </div>
    </div>
  </div>
</template>

<style lang="scss" scoped>
@import "@/shared/components/rowLabel";

.docs-reference {
  display: flex;
  flex-direction: column;
  gap: 32px;
}

.docs-reference__toolbar {
  display: flex;
  flex-direction: column;
  gap: 20px;
  padding: 20px 24px;
}

.docs-reference__facts {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 16px 40px;
}

.docs-reference__fact {
  display: flex;
  flex-direction: column;
  gap: 4px;
  min-width: 0;
}

.docs-reference__links {
  display: flex;
  flex-wrap: wrap;
  gap: 10px;
  margin-left: auto;
}

.docs-reference__authorize {
  padding-top: 20px;
  border-top: 1px solid var(--color-edge-faint);
}

.docs-reference__label {
  @include row-label;
  margin: 0;
  font-size: 10px;
  font-weight: 400;
  line-height: 1.3;
}

.docs-reference__mono {
  font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
  font-size: 13.5px;
  font-weight: 600;
  color: var(--color-lifted);
  overflow-wrap: anywhere;
}

.docs-reference__value {
  font-size: 13.5px;
  font-weight: 600;
  color: var(--color-lifted);
}

.docs-reference__failed {
  margin: 0;
  color: var(--color-text-dim);
}

.docs-reference__layout {
  display: grid;
  grid-template-columns: minmax(0, 1fr);
  gap: 32px;
  align-items: start;

  @media (min-width: 992px) {
    grid-template-columns: 18rem minmax(0, 1fr);
  }
}

.docs-reference__index {
  @media (min-width: 992px) {
    position: sticky;
    top: 1.5rem;
  }
}

.docs-reference__index-body {
  display: flex;
  flex-direction: column;
  gap: 18px;
  padding: 20px;

  @media (min-width: 992px) {
    max-height: calc(100vh - 3rem);
    overflow-y: auto;
  }
}

.docs-reference__matches {
  margin: -8px 0 0;
  font-size: 13px;
  color: var(--color-text-dim);
}

.docs-reference__nav {
  display: none;
  flex-direction: column;
  gap: 16px;

  @media (min-width: 992px) {
    display: flex;
  }
}

.docs-reference__area {
  display: flex;
  flex-direction: column;
  gap: 2px;

  .docs-reference__label {
    padding: 0 12px 6px;
  }
}

.docs-reference__nav-link {
  display: flex;
  justify-content: space-between;
  gap: 12px;
  padding: 8px 12px;
  border-radius: var(--radius-control, 8px);
  font-size: 14px;
  color: var(--color-text);
  text-decoration: none;

  &:hover,
  &:focus-visible {
    background: var(--color-control-hover);
    color: var(--color-lifted);
  }
}

.docs-reference__nav-link--open {
  background: color-mix(in srgb, var(--color-primary) 15%, transparent);
  color: var(--color-lifted);
}

.docs-reference__count {
  color: var(--color-text-dim);
}

.docs-reference__groups {
  display: flex;
  flex-direction: column;
  gap: 28px;
  min-width: 0;
}

.docs-reference__section {
  display: flex;
  flex-direction: column;
  gap: 12px;
}
</style>
