import type { RouteRecordRaw } from "vue-router";

export const routes: RouteRecordRaw[] = [
  {
    path: "",
    name: "api-auth-v1-guide",
    component: () => import("@/docs/pages/api/auth-v1/guide.vue"),
    meta: {
      title: "authApiV1Guide",
      nav: "hidden",
    },
  },
  {
    path: "schema/",
    name: "api-auth-v1-schema",
    component: () => import("@/docs/pages/api/auth-v1/index.vue"),
    meta: {
      title: "authApiV1Schema",
      nav: "hidden",
    },
  },
  // Old links still land on the guide. Unnamed, so the tab strip leaves it out,
  // and hidden, or the sidebar would link to it as the section's only page.
  {
    path: "openid/",
    redirect: {
      name: "api-auth-v1-guide",
    },
    meta: {
      nav: "hidden",
    },
  },
];
