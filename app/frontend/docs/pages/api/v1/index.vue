<script lang="ts">
export default {
  name: "ApiPage",
};
</script>

<script lang="ts" setup>
import PageHeader from "@/docs/components/PageHeader/index.vue";
import SwaggerReference from "@/docs/components/SwaggerReference/index.vue";

const schemaUrl = `${window.API_ENDPOINT}/schema.yaml`;
</script>

<template>
  <PageHeader
    eyebrow="API v1"
    title="API Reference"
    lead="Every endpoint of the public API, generated from the OpenAPI schema the API validates its requests against. Filter by tag or path, and authorize with OAuth to try personal endpoints."
  />

  <SwaggerReference :schema-url="schemaUrl" dom-id="swagger-ui" />
</template>
