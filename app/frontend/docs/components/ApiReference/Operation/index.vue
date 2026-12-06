<script lang="ts">
export default {
  name: "DocsApiOperation",
};
</script>

<script lang="ts" setup>
import Btn from "@/shared/components/base/Btn/index.vue";
import CodeExample from "@/docs/components/CodeExample/index.vue";
import ApiMethod from "@/docs/components/ApiReference/Method/index.vue";
import ApiFields from "@/docs/components/ApiReference/Fields/index.vue";
import ApiTryIt from "@/docs/components/ApiReference/TryIt/index.vue";
import { useReferenceContext } from "@/docs/components/ApiReference/context";
import {
  schemaExample,
  schemaFields,
  schemaType,
  type Operation,
} from "@/docs/components/ApiReference/spec";

type Props = {
  operation: Operation;
  open?: boolean;
};

const props = withDefaults(defineProps<Props>(), {
  open: false,
});

const emit = defineEmits<{
  toggle: [];
}>();

const { spec } = useReferenceContext();

const detailId = computed(() => `api-operation-${props.operation.id}`);

const bodyFields = computed(() =>
  schemaFields(spec, props.operation.requestBody),
);

const status = ref(
  props.operation.responses.find((response) => response.status.startsWith("2"))
    ?.status || props.operation.responses[0]?.status,
);

const response = computed(() =>
  props.operation.responses.find((entry) => entry.status === status.value),
);

const responseExample = computed(() => {
  if (!response.value?.schema) return undefined;
  return JSON.stringify(
    schemaExample(spec, response.value.schema),
    undefined,
    2,
  );
});

const statusTone = (code: string) => {
  if (code.startsWith("2")) return "post";
  if (code.startsWith("5")) return "delete";
  return "put";
};

const trying = ref(false);
</script>

<template>
  <div
    :id="operation.id"
    class="api-operation"
    :class="{ 'api-operation--open': open }"
    data-test="api-operation"
  >
    <button
      type="button"
      class="api-operation__head"
      :aria-expanded="open"
      :aria-controls="detailId"
      @click="emit('toggle')"
    >
      <ApiMethod :method="operation.method" />
      <code class="api-operation__path">{{ operation.path }}</code>
      <span class="api-operation__summary">{{ operation.summary }}</span>
      <i
        v-if="!operation.public"
        class="fa-light fa-lock api-operation__lock"
        aria-label="Needs sign-in"
        role="img"
      ></i>
      <i
        class="fa-light api-operation__chevron"
        :class="open ? 'fa-chevron-up' : 'fa-chevron-down'"
        aria-hidden="true"
      ></i>
    </button>

    <div v-if="open" :id="detailId" class="api-operation__detail">
      <p v-if="operation.description" class="api-operation__description">
        {{ operation.description }}
      </p>
      <div class="api-operation__columns">
        <div class="api-operation__column">
          <section v-if="operation.parameters.length">
            <h4 class="api-operation__label">Parameters</h4>
            <ApiFields :fields="operation.parameters" />
          </section>
          <section v-if="operation.requestBody">
            <h4 class="api-operation__label">
              Body
              <span class="api-operation__schema">
                {{ schemaType(spec, operation.requestBody) }}
              </span>
            </h4>
            <ApiFields v-if="bodyFields.length" :fields="bodyFields" />
          </section>
          <section v-if="!operation.public">
            <h4 class="api-operation__label">Access</h4>
            <p class="api-operation__access">
              Your FleetYards.net session, or a token with
              <template v-if="operation.scopes.length">one of</template>
              <template v-else>any scope.</template>
            </p>
            <ul v-if="operation.scopes.length" class="api-operation__scopes">
              <li v-for="scope in operation.scopes" :key="scope">
                <code>{{ scope }}</code>
              </li>
            </ul>
          </section>
          <p
            v-if="
              !operation.parameters.length &&
              !operation.requestBody &&
              operation.public
            "
            class="api-operation__access"
          >
            No parameters, and no sign-in needed.
          </p>
        </div>

        <div class="api-operation__column">
          <section>
            <div class="api-operation__responses" role="group">
              <h4 class="api-operation__label">Response</h4>
              <button
                v-for="entry in operation.responses"
                :key="entry.status"
                type="button"
                class="api-operation__status"
                :class="{
                  'api-operation__status--active': entry.status === status,
                }"
                :aria-pressed="entry.status === status"
                @click="status = entry.status"
              >
                <ApiMethod
                  :method="statusTone(entry.status)"
                  :label="entry.status"
                />
              </button>
            </div>
            <p v-if="response?.description" class="api-operation__response">
              {{ response.description }}
            </p>
            <div
              v-if="responseExample && response?.schema"
              class="api-operation__example"
            >
              <CodeExample
                :code="responseExample"
                language="json"
                :title="schemaType(spec, response.schema)"
                flush
              />
            </div>
          </section>
          <div class="api-operation__actions">
            <Btn
              :variant="trying ? 'ghost' : 'solid'"
              size="sm"
              data-test="api-operation-try"
              @click="trying = !trying"
            >
              <i
                class="fa-light"
                :class="trying ? 'fa-xmark' : 'fa-play'"
                aria-hidden="true"
              ></i>
              <span>{{ trying ? "Close" : "Try it" }}</span>
            </Btn>
          </div>
        </div>
      </div>
      <ApiTryIt v-if="trying" :operation="operation" />
    </div>
  </div>
</template>

<style lang="scss" scoped>
@import "@/shared/components/rowLabel";

.api-operation {
  background: var(--color-control);
  border: 1px solid var(--color-edge-soft);
  border-radius: var(--radius-surface-slim, 12px);
  transition: background-color 150ms ease;

  &:hover:not(.api-operation--open) {
    background: var(--color-control-hover);
  }
}

.api-operation--open {
  border-color: color-mix(in srgb, var(--color-primary) 60%, transparent);
}

.api-operation__head {
  display: flex;
  align-items: center;
  gap: 16px;
  width: 100%;
  padding: 14px 18px;
  background: none;
  border: 0;
  color: var(--color-text);
  font: inherit;
  text-align: left;
  cursor: pointer;

  &:focus {
    outline: none;
  }

  &:focus-visible {
    outline: 2px solid var(--color-primary);
    outline-offset: -2px;
    border-radius: var(--radius-surface-slim, 12px);
  }

  @media (max-width: 767px) {
    flex-wrap: wrap;
    gap: 8px 12px;
  }
}

.api-operation__path {
  font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
  font-size: 13.5px;
  font-weight: 600;
  color: var(--color-lifted);
  overflow-wrap: anywhere;
}

.api-operation__summary {
  flex: 1 1 12rem;
  min-width: 0;
  font-size: 14px;

  @media (max-width: 767px) {
    order: 3;
    flex-basis: 100%;
  }
}

.api-operation__response {
  margin: 0;
  font-size: 13.5px;
  color: var(--color-text-dim);

  &::first-letter {
    text-transform: uppercase;
  }
}

.api-operation__lock {
  margin-left: auto;
  color: var(--color-muted);
}

.api-operation__chevron {
  color: var(--color-text-dim);
}

.api-operation__detail {
  display: flex;
  flex-direction: column;
  gap: 18px;
  margin: 0 22px;
  padding: 18px 0 22px;
  border-top: 1px solid var(--color-edge-faint);

  @media (max-width: 575px) {
    margin: 0 14px;
  }
}

.api-operation__description {
  margin: 0;
  font-size: 14px;
  line-height: 1.6;
  white-space: pre-line;
}

.api-operation__columns {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(min(100%, 22rem), 1fr));
  gap: 24px 32px;
}

.api-operation__column {
  display: flex;
  flex-direction: column;
  gap: 20px;
  min-width: 0;

  section {
    display: flex;
    flex-direction: column;
    gap: 12px;
  }
}

.api-operation__label {
  @include row-label;
  display: flex;
  align-items: baseline;
  gap: 10px;
  margin: 0;
  font-size: 10px;
  font-weight: 400;
  line-height: 1.3;
}

.api-operation__schema {
  font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
  font-size: 12px;
  letter-spacing: 0;
  text-transform: none;
  color: var(--color-text);
}

.api-operation__access {
  margin: 0;
  font-size: 13.5px;
  color: var(--color-text);
}

.api-operation__scopes {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
  margin: 0;
  padding: 0;
  list-style: none;

  code {
    display: inline-block;
    padding: 4px 10px;
    border: 1px solid var(--color-edge);
    border-radius: var(--radius-control, 8px);
    font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
    font-size: 12px;
    color: var(--color-lifted);
  }
}

.api-operation__responses {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 8px;

  .api-operation__label {
    margin-right: 4px;
  }
}

.api-operation__status {
  display: flex;
  padding: 0;
  overflow: hidden;
  background: none;
  border: 1px solid transparent;
  border-radius: 8px;
  cursor: pointer;
  opacity: 0.7;

  &:hover,
  &:focus-visible {
    opacity: 1;
  }

  > .api-method {
    padding: 5px 10px;
    border-radius: 0;
  }
}

.api-operation__status--active {
  border-color: var(--color-edge);
  opacity: 1;
}

.api-operation__example {
  max-height: 26rem;
  overflow-y: auto;
  border-radius: 12px;
}

.api-operation__actions {
  display: flex;
  justify-content: flex-end;
  gap: 10px;
}
</style>
