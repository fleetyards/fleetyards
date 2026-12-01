import type { RouteRecordRaw } from "vue-router";

export const routes: RouteRecordRaw[] = [
  {
    path: "",
    name: "fleet-task-forces",
    component: () =>
      import("@/frontend/pages/fleets/[slug]/task-forces/index.vue"),
    meta: {
      title: "fleets.taskForces.index",
      needsAuthentication: true,
      customTitle: true,
    },
  },
  {
    path: ":taskForce/",
    name: "fleet-task-force",
    component: () =>
      import("@/frontend/pages/fleets/[slug]/task-forces/[taskForce].vue"),
    meta: {
      title: "fleets.taskForces.show",
      needsAuthentication: true,
      customTitle: true,
    },
  },
];
