<script lang="ts">
export default {
  name: "DocsApiAuthorize",
};
</script>

<script lang="ts" setup>
import Btn from "@/shared/components/base/Btn/index.vue";
import FormInput from "@/shared/components/base/FormInput/index.vue";
import { useCopy } from "@/docs/composables/useCopy";
import { authorize, redirectUri } from "@/docs/components/ApiReference/oauth";

type Props = {
  authorizationUrl: string;
  tokenUrl: string;
  scopes: Record<string, string>;
};

const props = defineProps<Props>();

const token = defineModel<string>({ required: true });

const { copy } = useCopy();

const expanded = ref(false);
const clientId = ref("");
const selected = ref<string[]>([]);
const pasted = ref("");
const signingIn = ref(false);
const failure = ref<string>();

const callback = redirectUri();

const toggleScope = (scope: string) => {
  selected.value = selected.value.includes(scope)
    ? selected.value.filter((entry) => entry !== scope)
    : [...selected.value, scope];
};

const signIn = async () => {
  signingIn.value = true;
  failure.value = undefined;
  try {
    token.value = await authorize({
      authorizationUrl: props.authorizationUrl,
      tokenUrl: props.tokenUrl,
      clientId: clientId.value.trim(),
      scopes: selected.value,
    });
    expanded.value = false;
  } catch (error) {
    failure.value = (error as Error).message;
  } finally {
    signingIn.value = false;
  }
};

const usePasted = () => {
  token.value = pasted.value.trim();
  pasted.value = "";
  expanded.value = false;
};

const forget = () => {
  token.value = "";
};
</script>

<template>
  <div class="api-authorize" data-test="api-authorize">
    <div class="api-authorize__bar">
      <div class="api-authorize__state">
        <span class="api-authorize__label">Authorization</span>
        <span
          class="api-authorize__value"
          :class="{ 'api-authorize__value--set': token }"
        >
          {{
            token
              ? "Token set — requests send it"
              : "Your FleetYards.net session, if you are signed in"
          }}
        </span>
      </div>
      <Btn
        v-if="token"
        variant="ghost"
        size="md"
        data-test="api-authorize-forget"
        @click="forget"
      >
        <i class="fa-light fa-trash" aria-hidden="true"></i>
        <span>Forget token</span>
      </Btn>
      <Btn
        v-else
        size="md"
        :active="expanded"
        :aria-expanded="expanded"
        data-test="api-authorize-toggle"
        @click="expanded = !expanded"
      >
        <i class="fa-light fa-key" aria-hidden="true"></i>
        <span>Use a token</span>
      </Btn>
    </div>

    <div v-if="expanded && !token" class="api-authorize__form">
      <div class="api-authorize__column">
        <h4 class="api-authorize__label">Sign in with your OAuth app</h4>
        <p class="api-authorize__text">
          Add
          <button
            type="button"
            class="api-authorize__callback"
            title="Copy"
            @click="copy(callback)"
          >
            <code>{{ callback }}</code>
            <i class="fa-light fa-copy" aria-hidden="true"></i>
          </button>
          as a redirect URI of your app first.
        </p>
        <FormInput
          v-model="clientId"
          name="apiAuthorizeClientId"
          label="Client ID"
        />
        <div class="api-authorize__scopes" role="group" aria-label="Scopes">
          <button
            v-for="(description, scope) in scopes"
            :key="scope"
            type="button"
            class="api-authorize__scope"
            :class="{ 'api-authorize__scope--on': selected.includes(scope) }"
            :aria-pressed="selected.includes(scope)"
            v-tooltip="description"
            @click="toggleScope(scope)"
          >
            {{ scope }}
          </button>
        </div>
        <div class="api-authorize__actions">
          <Btn
            :loading="signingIn"
            :disabled="!clientId.trim()"
            data-test="api-authorize-sign-in"
            @click="signIn"
          >
            <i class="fa-light fa-right-to-bracket" aria-hidden="true"></i>
            <span>Sign in</span>
          </Btn>
        </div>
        <p v-if="failure" class="api-authorize__failure" role="alert">
          {{ failure }}
        </p>
      </div>
      <div class="api-authorize__column">
        <h4 class="api-authorize__label">Or paste an access token</h4>
        <FormInput
          v-model="pasted"
          name="apiAuthorizeToken"
          type="password"
          label="Access token"
          autocomplete="off"
        />
        <div class="api-authorize__actions">
          <Btn
            variant="ghost"
            :disabled="!pasted.trim()"
            data-test="api-authorize-use"
            @click="usePasted"
          >
            <span>Use token</span>
          </Btn>
        </div>
      </div>
    </div>
  </div>
</template>

<style lang="scss" scoped>
@import "@/shared/components/rowLabel";

.api-authorize {
  display: flex;
  flex-direction: column;
  gap: 20px;
}

.api-authorize__bar {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 12px 24px;
}

.api-authorize__state {
  display: flex;
  flex-direction: column;
  gap: 4px;
  margin-right: auto;
}

.api-authorize__label {
  @include row-label;
  margin: 0;
  font-size: 10px;
  font-weight: 400;
  line-height: 1.3;
}

.api-authorize__value {
  font-size: 13.5px;
  font-weight: 600;
  color: var(--color-text-dim);
}

.api-authorize__value--set {
  color: var(--color-lifted);
}

.api-authorize__form {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(min(100%, 20rem), 1fr));
  gap: 24px 40px;
  padding-top: 20px;
  border-top: 1px solid var(--color-edge-faint);
}

.api-authorize__column {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.api-authorize__text {
  margin: 0;
  font-size: 13.5px;
}

.api-authorize__callback {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  padding: 0;
  background: none;
  border: 0;
  color: var(--color-lifted);
  font: inherit;
  cursor: pointer;

  code {
    font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
    font-size: 12.5px;
    overflow-wrap: anywhere;
  }
}

.api-authorize__scopes {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
}

.api-authorize__scope {
  padding: 5px 10px;
  background: var(--color-control);
  border: 1px solid var(--color-edge);
  border-radius: var(--radius-control, 8px);
  color: var(--color-text);
  font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
  font-size: 12px;
  cursor: pointer;

  &:hover {
    background: var(--color-control-hover);
  }
}

.api-authorize__scope--on {
  border-color: var(--color-primary);
  color: var(--color-lifted);
}

.api-authorize__actions {
  display: flex;
  justify-content: flex-end;
}

.api-authorize__failure {
  margin: 0;
  color: var(--color-danger);
}
</style>
