<script lang="ts">
export default {
  name: "ApiErrorsPage",
};
</script>

<script lang="ts" setup>
import BaseTable from "@/shared/components/base/Table/index.vue";
import type { BaseTableCol } from "@/shared/components/base/Table/types";
import PageHeader from "@/docs/components/PageHeader/index.vue";
import SectionHeading from "@/docs/components/SectionHeading/index.vue";
import CodeExample from "@/docs/components/CodeExample/index.vue";

interface StatusRow {
  status: string;
  meaning: string;
  what: string;
}

const statuses: StatusRow[] = [
  {
    status: "400",
    meaning: "Bad Request",
    what: "The request does not match the schema, or the record would not be valid. Fix the request; repeating it changes nothing.",
  },
  {
    status: "401",
    meaning: "Unauthorized",
    what: "No token, or one that is unknown, expired or revoked. Refresh the token, or ask the user to authorize again.",
  },
  {
    status: "403",
    meaning: "Forbidden",
    what: "The token lacks a scope the endpoint accepts (code insufficient_scope, with a WWW-Authenticate header naming the error), or the user has no right to this record or action. A refresh does not add a scope: ask the user to authorize again with the scopes named in the message.",
  },
  {
    status: "404",
    meaning: "Not Found",
    what: "No such record, or one the caller may not see, such as a private hangar.",
  },
  {
    status: "422",
    meaning: "Unprocessable Content",
    what: "The request is well formed but the action cannot run in the record's current state.",
  },
  {
    status: "429",
    meaning: "Too Many Requests",
    what: "A rate limit is used up. Wait the number of seconds in Retry-After.",
  },
  {
    status: "5xx",
    meaning: "Server Error",
    what: "Something broke on our side. Retry later, with a growing pause between attempts.",
  },
];

const statusColumns: BaseTableCol<StatusRow>[] = [
  { name: "status", label: "Status", width: "90px" },
  { name: "meaning", label: "Meaning", width: "200px" },
  { name: "what", label: "What to do" },
];

const standardExample = `{
  "code": "not_found",
  "message": "No Model found"
}`;

const recordExample = `{
  "code": "validation_error.carts.create",
  "message": "List could not be created.",
  "errors": [
    {
      "attribute": "name",
      "messages": [
        { "code": "blank", "message": "Name can't be blank" }
      ]
    }
  ]
}`;

const requestExample = `{
  "error": "Request validation failed",
  "details": [
    "Invalid query parameter 'q': object property at \`/foo\` is a disallowed additional property"
  ]
}`;
</script>

<template>
  <PageHeader
    eyebrow="API v1"
    title="Errors"
    lead="Errors come as JSON with a stable, machine-readable code next to a message meant for people. Branch on the status and the code, never on the message."
  />

  <BaseTable
    :records="statuses"
    :columns="statusColumns"
    primary-key="status"
    data-test="api-error-statuses"
  >
    <template #col-status="{ record }">
      <code class="error-status">{{ record.status }}</code>
    </template>
  </BaseTable>

  <SectionHeading
    title="The error body"
    lead="Nearly every error carries a code and a message."
  />
  <CodeExample :code="standardExample" language="json" title="404 Not Found" />

  <SectionHeading
    title="Invalid records"
    lead="When a record cannot be saved, the errors list names each attribute with its own codes and messages, ready to show next to a form field."
  />
  <CodeExample :code="recordExample" language="json" title="400 Bad Request" />

  <SectionHeading
    title="Requests that do not match the schema"
    lead="Parameters and bodies are checked against the OpenAPI schema before the endpoint runs. A request that fails the check is answered with a different shape: an error and a list of details."
  />
  <CodeExample :code="requestExample" language="json" title="400 Bad Request" />
</template>

<style lang="scss" scoped>
.error-status {
  font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
  font-weight: 700;
  color: var(--color-lifted);
}
</style>
