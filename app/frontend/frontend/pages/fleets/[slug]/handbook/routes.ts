import type { RouteRecordRaw } from "vue-router";

export const routes: RouteRecordRaw[] = [
  {
    path: "",
    name: "fleet-handbook",
    component: () =>
      import("@/frontend/pages/fleets/[slug]/handbook/index.vue"),
    meta: {
      title: "fleets.handbook.index",
      needsAuthentication: true,
      customTitle: true,
    },
  },
  {
    path: ":pageId/",
    name: "fleet-handbook-page",
    component: () =>
      import("@/frontend/pages/fleets/[slug]/handbook/[pageId].vue"),
    meta: {
      title: "fleets.handbook.show",
      needsAuthentication: true,
      customTitle: true,
    },
  },
];
