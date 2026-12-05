<script lang="ts">
export default {
  name: "ApiPaginationPage",
};
</script>

<script lang="ts" setup>
import BaseText from "@/shared/components/base/Text/index.vue";
import BaseTable from "@/shared/components/base/Table/index.vue";
import type { BaseTableCol } from "@/shared/components/base/Table/types";
import PageHeader from "@/docs/components/PageHeader/index.vue";
import SectionHeading from "@/docs/components/SectionHeading/index.vue";
import CodeExample from "@/docs/components/CodeExample/index.vue";

const apiEndpoint = window.API_ENDPOINT;

interface Param {
  name: string;
  description: string;
}

const params: Param[] = [
  {
    name: "page",
    description:
      "The page to return, counted from 1. Leave it out for the first page.",
  },
  {
    name: "perPage",
    description:
      "Items per page. A size above the list's maximum gets the maximum; a value that is not a number gets the default. Lists that offer it take all to return everything at once.",
  },
];

const paramColumns: BaseTableCol<Param>[] = [
  { name: "name", label: "Parameter", width: "160px" },
  { name: "description", label: "Description" },
];

interface MetaField {
  name: string;
  description: string;
}

const metaFields: MetaField[] = [
  { name: "totalCount", description: "Items across all pages." },
  { name: "currentPage", description: "The page this response holds." },
  { name: "totalPages", description: "How many pages there are." },
  { name: "perPage", description: "Items per page in this response." },
  { name: "defaultPerPage", description: "The size used without perPage." },
  { name: "maxPerPage", description: "The largest size this list allows." },
  {
    name: "perPageSteps",
    description: "Suggested sizes, with all where the list allows it.",
  },
];

const requestExample = `curl '${apiEndpoint}/models?page=2&perPage=48'`;

const responseExample = `{
  "items": [ ... ],
  "meta": {
    "pagination": {
      "totalCount": 251,
      "currentPage": 2,
      "totalPages": 6,
      "perPage": 48,
      "defaultPerPage": 24,
      "maxPerPage": 240,
      "perPageSteps": [12, 24, 48, 96, 144, 240, "all"]
    }
  }
}`;

const loopExample = `let page = 1;
let totalPages = 1;

do {
  const response = await fetch(
    \`${apiEndpoint}/models?page=\${page}&perPage=240\`,
  );
  const { items, meta } = await response.json();

  handle(items);

  totalPages = meta.pagination.totalPages;
  page += 1;
} while (page <= totalPages);`;

const linkExample = `Link: <${apiEndpoint}/models/anvl-carrack/images/>; rel="self",
      <${apiEndpoint}/models/anvl-carrack/images/?page=1&per_page=5>; rel="first",
      <${apiEndpoint}/models/anvl-carrack/images/?page=2&per_page=5>; rel="next",
      <${apiEndpoint}/models/anvl-carrack/images/?page=26&per_page=5>; rel="last"`;
</script>

<template>
  <PageHeader
    eyebrow="API v1"
    title="Pagination"
    lead="Lists return one page at a time. Each list has its own default and maximum page size, and every response says where it stands."
  />

  <BaseTable
    :records="params"
    :columns="paramColumns"
    primary-key="name"
    data-test="pagination-params"
  >
    <template #col-name="{ record }">
      <code class="pagination-code">{{ record.name }}</code>
    </template>
  </BaseTable>

  <CodeExample :code="requestExample" language="bash" />

  <SectionHeading
    title="Where you are"
    lead="A paginated list answers with its items and a meta.pagination block. Read the sizes from there rather than hard-coding them: they differ between lists."
  />

  <div class="pagination-meta">
    <CodeExample
      :code="responseExample"
      language="json"
      class="pagination-meta__code"
    />
    <dl class="pagination-meta__fields">
      <div v-for="field in metaFields" :key="field.name">
        <dt><code class="pagination-code">{{ field.name }}</code></dt>
        <dd>{{ field.description }}</dd>
      </div>
    </dl>
  </div>

  <SectionHeading
    title="Walking every page"
    lead="Ask for the largest page the list allows and stop at totalPages."
  />
  <CodeExample :code="loopExample" language="javascript" />

  <SectionHeading
    title="Link header"
    lead="Some lists also send a Link header with the neighbouring pages, as GitHub's API does."
  />
  <CodeExample :code="linkExample" language="http" />
  <BaseText muted class="pagination-note">
    Not every list sends it, so treat it as a convenience and use
    meta.pagination as the source of truth.
  </BaseText>
</template>

<style lang="scss" scoped>
.pagination-code {
  font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
  font-size: 13px;
  font-weight: 600;
  color: var(--color-lifted);
}

.pagination-meta {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(min(100%, 340px), 1fr));
  gap: 0 2rem;
  align-items: start;
}

.pagination-meta__fields {
  margin: 1.5rem 0;
  padding: 0.25rem 1.25rem;
  background: var(--color-surface);
  border: 1px solid var(--color-edge);
  border-radius: 12px;

  > div:last-child {
    border-bottom: 0;
  }

  > div {
    display: grid;
    grid-template-columns: 9.5rem 1fr;
    gap: 1rem;
    padding: 0.5rem 0;
    border-bottom: 1px solid var(--color-edge);
  }

  dd {
    margin: 0;
    color: var(--color-text-dim);
    font-size: 14px;
  }
}

.pagination-note {
  max-width: 760px;
}
</style>
