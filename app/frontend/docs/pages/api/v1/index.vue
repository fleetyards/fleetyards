<script lang="ts">
export default {
  name: "ApiPage",
};
</script>

<script lang="ts" setup>
import PageHeader from "@/docs/components/PageHeader/index.vue";
import ApiReference from "@/docs/components/ApiReference/index.vue";

const schemaUrl = `${window.API_ENDPOINT}/schema.yaml`;
</script>

<template>
  <PageHeader
    eyebrow="API v1"
    title="API Reference"
    lead="Every endpoint of the public API, generated from the OpenAPI schema the API validates its requests against. Search it with ⌘K, and sign in with OAuth under Authentication to try personal endpoints."
  />

  <ApiReference :schema-url="schemaUrl" />
</template>
