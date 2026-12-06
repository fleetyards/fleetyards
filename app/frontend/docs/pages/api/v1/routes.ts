import type { RouteRecordRaw } from "vue-router";

export const routes: RouteRecordRaw[] = [
  {
    path: "",
    name: "api-v1-schema",
    component: () => import("@/docs/pages/api/v1/index.vue"),
    meta: {
      title: "apiV1Schema",
      nav: "hidden",
    },
  },
  {
    path: "authentication/",
    name: "api-v1-authentication",
    component: () => import("@/docs/pages/api/v1/authentication.vue"),
    meta: {
      title: "apiV1Authentication",
      nav: "hidden",
    },
  },
  {
    path: "pagination/",
    name: "api-v1-pagination",
    component: () => import("@/docs/pages/api/v1/pagination.vue"),
    meta: {
      title: "apiV1Pagination",
      nav: "hidden",
    },
  },
  {
    path: "rate-limits/",
    name: "api-v1-rate-limits",
    component: () => import("@/docs/pages/api/v1/rate-limits.vue"),
    meta: {
      title: "apiV1RateLimits",
      nav: "hidden",
    },
  },
  {
    path: "errors/",
    name: "api-v1-errors",
    component: () => import("@/docs/pages/api/v1/errors.vue"),
    meta: {
      title: "apiV1Errors",
      nav: "hidden",
    },
  },
];
