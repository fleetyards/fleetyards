<script lang="ts">
export default {
  name: "AuthApiSchemaPage",
};
</script>

<script lang="ts" setup>
import PageHeader from "@/docs/components/PageHeader/index.vue";
import SwaggerReference from "@/docs/components/SwaggerReference/index.vue";

const schemaUrl = `${window.OAUTH_ENDPOINT}/v1/schema.yaml`;
</script>

<template>
  <PageHeader
    eyebrow="Auth API v1"
    title="OAuth Reference"
    lead="The consent step of the authorization flow: what the authorize page asks for, grants and denies. Token, revocation and introspection follow the OAuth 2 standards; the OAuth guide shows them."
  />

  <SwaggerReference :schema-url="schemaUrl" dom-id="swagger-ui-auth" />
</template>
