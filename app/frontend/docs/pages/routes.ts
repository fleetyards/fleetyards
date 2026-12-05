import type { RouteRecordRaw } from "vue-router";
import { routes as apiV1Routes } from "./api/v1/routes";
import { routes as authApiV1Routes } from "./api/auth-v1/routes";

export const routes: RouteRecordRaw[] = [
  {
    path: "/",
    name: "home",
    component: () => import("@/docs/pages/index.vue"),
    meta: {
      title: "docsOverview",
      icon: "fa-duotone fa-compass",
      mobileNav: 0,
    },
  },
  {
    path: "/api/",
    name: "api",
    redirect: {
      name: "api-v1-schema",
    },
    meta: {
      nav: "hidden",
    },
  },
  {
    path: "/api/v1/",
    name: "api-v1",
    component: () => import("@/docs/pages/api/v1.vue"),
    redirect: {
      name: "api-v1-schema",
    },
    meta: {
      title: "apiV1",
      icon: "fa-duotone fa-brackets-curly",
      mobileNav: 1,
    },
    children: apiV1Routes,
  },
  {
    path: "/api/auth/v1/",
    name: "api-auth-v1",
    component: () => import("@/docs/pages/api/auth-v1.vue"),
    redirect: {
      name: "api-auth-v1-guide",
    },
    meta: {
      title: "authApiV1",
      icon: "fa-duotone fa-shield-check",
      mobileNav: 2,
    },
    children: authApiV1Routes,
  },
  {
    path: "/game-sync/",
    name: "game-sync",
    component: () => import("@/docs/pages/game-sync.vue"),
    meta: {
      title: "gameSync",
      icon: "fa-duotone fa-satellite-dish",
      mobileNav: 3,
    },
  },
  {
    path: "/embed/",
    name: "embed",
    component: () => import("@/docs/pages/embed.vue"),
    meta: {
      title: "embed",
      icon: "fa-duotone fa-arrow-up-from-square",
      mobileNav: 4,
    },
  },
  {
    path: "/media/",
    name: "media",
    component: () => import("@/docs/pages/media.vue"),
    meta: {
      title: "media",
      icon: "fa-duotone fa-photo-film",
      mobileNav: 5,
    },
  },
];
