import type { RouteRecordRaw } from "vue-router";
import { FeatureFlagName } from "@/services/fyApi";

export const routes: RouteRecordRaw[] = [
  {
    path: "",
    name: "ship",
    component: () => import("@/frontend/pages/ships/[slug]/index.vue"),
    meta: {
      customTitle: true,
    },
  },
  {
    path: "images/",
    name: "ship-images",
    component: () => import("@/frontend/pages/ships/[slug]/images.vue"),
    meta: {
      customTitle: true,
    },
  },
  {
    path: "videos/",
    name: "ship-videos",
    component: () => import("@/frontend/pages/ships/[slug]/videos.vue"),
    meta: {
      customTitle: true,
    },
  },
  {
    path: "views/",
    name: "ship-views",
    component: () => import("@/frontend/pages/ships/[slug]/views.vue"),
    meta: {
      customTitle: true,
      feature: FeatureFlagName.SHIP_DETAIL_REDESIGN,
    },
  },
  {
    path: "history/",
    name: "ship-history",
    component: () => import("@/frontend/pages/ships/[slug]/history.vue"),
    meta: {
      customTitle: true,
    },
  },
  {
    path: "viewer/",
    name: "ship-viewer",
    component: () => import("@/frontend/pages/ships/[slug]/viewer.vue"),
    meta: {
      customTitle: true,
    },
  },
];
