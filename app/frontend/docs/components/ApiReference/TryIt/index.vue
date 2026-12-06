<script lang="ts">
export default {
  name: "DocsApiTryIt",
};
</script>

<script lang="ts" setup>
import Btn from "@/shared/components/base/Btn/index.vue";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import FormTextarea from "@/shared/components/base/FormTextarea/index.vue";
import CodeExample from "@/docs/components/CodeExample/index.vue";
import ApiMethod from "@/docs/components/ApiReference/Method/index.vue";
import { useReferenceContext } from "@/docs/components/ApiReference/context";
import {
  curlCommand,
  requestUrl,
  schemaExample,
  type Operation,
} from "@/docs/components/ApiReference/spec";

type Props = {
  operation: Operation;
};

const props = defineProps<Props>();

const { spec, server, token } = useReferenceContext();

const inputs = computed(() =>
  props.operation.parameters.filter(
    (parameter) =>
      parameter.editable &&
      (parameter.in === "path" || parameter.in === "query"),
  ),
);

const values = ref<Record<string, string>>({});

const body = ref(
  props.operation.requestBody
    ? JSON.stringify(
        schemaExample(spec, props.operation.requestBody),
        undefined,
        2,
      )
    : "",
);

const curl = computed(() =>
  curlCommand(server, props.operation, values.value, body.value),
);

interface Result {
  status: number;
  statusText: string;
  duration: number;
  body: string;
  json: boolean;
}

const sending = ref(false);
const result = ref<Result>();
const failure = ref<string>();

const missing = computed(() =>
  inputs.value.some(
    (parameter) => parameter.required && !values.value[parameter.name]?.trim(),
  ),
);

const send = async () => {
  sending.value = true;
  failure.value = undefined;
  const started = performance.now();

  try {
    const headers: Record<string, string> = { Accept: "application/json" };
    if (token.value) headers.Authorization = `Bearer ${token.value}`;
    if (body.value.trim()) headers["Content-Type"] = "application/json";

    // The docs live on their own subdomain; including credentials sends the
    // reader's FleetYards.net session along, so personal endpoints answer
    // without a token for anyone signed in there.
    const response = await fetch(
      requestUrl(server, props.operation, values.value),
      {
        method: props.operation.method.toUpperCase(),
        headers,
        credentials: "include",
        body: body.value.trim() || undefined,
      },
    );
    const text = await response.text();

    let formatted = text;
    let json = false;
    try {
      formatted = JSON.stringify(JSON.parse(text), undefined, 2);
      json = true;
    } catch {
      json = false;
    }

    result.value = {
      status: response.status,
      statusText: response.statusText,
      duration: Math.round(performance.now() - started),
      body: formatted,
      json,
    };
  } catch {
    result.value = undefined;
    failure.value =
      "The request did not reach the API. Check your connection, or whether the browser blocked it.";
  } finally {
    sending.value = false;
  }
};

const statusTone = computed(() => {
  const status = result.value?.status || 0;
  if (status >= 500) return "delete";
  if (status >= 400) return "put";
  return "post";
});
</script>

<template>
  <div class="api-try" data-test="api-try">
    <div v-if="inputs.length" class="api-try__inputs">
      <FormInput
        v-for="parameter in inputs"
        :key="parameter.name"
        v-model="values[parameter.name]"
        :name="`${operation.id}-${parameter.name}`"
        :label="`${parameter.name}${parameter.required ? ' *' : ''}`"
        :placeholder="parameter.type"
      />
    </div>
    <FormTextarea
      v-if="operation.requestBody"
      v-model="body"
      :name="`${operation.id}-body`"
      label="Body"
    />
    <CodeExample :code="curl" language="bash" flush />
    <div class="api-try__actions">
      <span v-if="!operation.public && !token" class="api-try__hint">
        Sends your FleetYards.net session. Add a token above to act as an app.
      </span>
      <Btn
        :loading="sending"
        :disabled="missing"
        data-test="api-try-send"
        @click="send"
      >
        <i class="fa-light fa-paper-plane" aria-hidden="true"></i>
        <span>Send request</span>
      </Btn>
    </div>
    <p v-if="failure" class="api-try__failure" role="alert">{{ failure }}</p>
    <div v-if="result" class="api-try__result" data-test="api-try-result">
      <div class="api-try__status">
        <span class="api-try__label">Response</span>
        <ApiMethod :method="statusTone" :label="String(result.status)" />
        <span class="api-try__meta">
          {{ result.statusText }} · {{ result.duration }} ms
        </span>
      </div>
      <div v-if="result.body" class="api-try__output">
        <CodeExample
          :code="result.body"
          :language="result.json ? 'json' : 'plaintext'"
          flush
        />
      </div>
    </div>
  </div>
</template>

<style lang="scss" scoped>
@import "@/shared/components/rowLabel";

.api-try {
  display: flex;
  flex-direction: column;
  gap: 16px;
  padding-top: 18px;
  border-top: 1px solid var(--color-edge-faint);
}

.api-try__inputs {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(min(100%, 14rem), 1fr));
  gap: 0 16px;
}

.api-try__actions {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: flex-end;
  gap: 12px 16px;
}

.api-try__hint {
  font-size: 13px;
  color: var(--color-text-dim);
}

.api-try__failure {
  margin: 0;
  color: var(--color-danger);
}

.api-try__result {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.api-try__status {
  display: flex;
  align-items: center;
  gap: 10px;
}

.api-try__label {
  @include row-label;
  font-size: 10px;
}

.api-try__meta {
  font-size: 13px;
  color: var(--color-text-dim);
}

.api-try__output {
  max-height: 28rem;
  overflow-y: auto;
  border-radius: 12px;
}
</style>
