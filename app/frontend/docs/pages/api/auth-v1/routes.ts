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
  // Unnamed, so the tab strip leaves it out; old links still land on the guide.
  {
    path: "openid/",
    redirect: {
      name: "api-auth-v1-guide",
    },
  },
];
