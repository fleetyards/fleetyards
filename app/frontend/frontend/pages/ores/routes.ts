import type { RouteRecordRaw } from "vue-router";

export const routes: RouteRecordRaw[] = [
  {
    path: "",
    name: "ores",
    component: () => import("@/frontend/pages/ores/index.vue"),
    meta: {
      mobileBack: true,
      title: "ores.index",
      nav: "main",
    },
  },
  {
    path: ":slug/",
    name: "ore",
    component: () => import("@/frontend/pages/ores/[slug].vue"),
    meta: {
      customTitle: true,
    },
  },
];
