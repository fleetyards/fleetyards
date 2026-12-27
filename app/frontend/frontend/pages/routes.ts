import type { RouteRecordRaw } from "vue-router";
import { routes as compareRoutes } from "@/frontend/pages/compare/routes";
import { routes as fleetsRoutes } from "@/frontend/pages/fleets/routes";
import { routes as friendsRoutes } from "@/frontend/pages/friends/routes";
import { routes as hangarRoutes } from "@/frontend/pages/hangar/routes";
import { routes as locationsRoutes } from "@/frontend/pages/locations/routes";
import { routes as settingsRoutes } from "@/frontend/pages/settings/routes";
import { routes as shipsRoutes } from "@/frontend/pages/ships/routes";
import {
  catalogueEntryRoute,
  catalogueTenantRoutes,
} from "@/frontend/pages/catalogue/tenants";
import { routes as toolsRoutes } from "@/frontend/pages/tools/routes";
import { routes as visualTestsRoutes } from "@/frontend/pages/visual-tests/routes";

const VisualTestsRoutes =
  import.meta.env.MODE !== "production"
    ? [
        {
          name: "visual-tests",
          path: "/visual-tests/",
          component: () => import("@/frontend/pages/visual-tests.vue"),
          children: visualTestsRoutes,
          meta: { hideHeaderSearch: true },
          // Named rather than the array's first entry: that was whichever
          // page happened to be added at the top, and the nav opens on
          // typography.
          redirect: { name: "visual-tests-typography" },
        },
      ]
    : [];

export const routes: RouteRecordRaw[] = [
  {
    path: "/",
    name: "home",
    component: () => import("@/frontend/pages/index.vue"),
    meta: {
      hideHeaderSearch: true,
      title: "home",
      nav: "main",
    },
  },
  {
    path: "/impressum/",
    name: "impressum",
    component: () => import("@/frontend/pages/impressum.vue"),
    meta: {
      title: "impressum",
      nav: "footer",
    },
  },
  {
    // The same content as the footer's support modal, at an address a post or a
    // message can link to.
    path: "/support/",
    name: "support",
    component: () => import("@/frontend/pages/support.vue"),
    meta: {
      title: "support",
    },
  },
  {
    path: "/overlay/",
    name: "overlay",
    component: () => import("@/frontend/pages/overlay.vue"),
    meta: {
      title: "overlay",
    },
  },
  {
    path: "/enlist/",
    name: "enlist",
    component: () => import("@/frontend/pages/enlist.vue"),
    meta: {
      title: "enlist",
    },
  },
  {
    // Where the web app manifest's `share_target` sends a link shared into the
    // installed app.
    path: "/share/",
    name: "share",
    component: () => import("@/frontend/pages/share.vue"),
    meta: {
      hideHeaderSearch: true,
      title: "share",
    },
  },
  {
    path: "/privacy-policy/",
    name: "privacy-policy",
    component: () => import("@/frontend/pages/privacy-policy.vue"),
    meta: {
      title: "privacyPolicy",
      nav: "footer",
    },
  },
  {
    path: "/fleetcharts/:token/",
    name: "fleetchart-layout",
    component: () => import("@/frontend/pages/fleetcharts/[token].vue"),
    meta: {
      title: "hangar.sharedFleetchartLayout",
    },
  },
  {
    path: "/hangar/",
    component: () => import("@/frontend/pages/hangar.vue"),
    children: hangarRoutes,
    redirect: { name: hangarRoutes[0].name },
    meta: {
      nav: "main",
    },
  },
  {
    path: "/compare/",
    component: () => import("@/frontend/pages/compare.vue"),
    children: compareRoutes,
    meta: {
      nav: "main",
    },
  },
  {
    // Every catalogue lives under this one path, so the section reads as a
    // section in the URL as well as the nav. `/catalogue` itself lands on the
    // first tenant in `CATALOGUE_TENANTS`, and the tenants' own paths are built
    // from the same list, so the section has one place that decides its order.
    path: "/catalogue/",
    redirect: { name: catalogueEntryRoute },
  },
  ...catalogueTenantRoutes,
  // A place is somewhere you go rather than something you buy or fit, so it
  // sits beside the catalogue rather than inside it.
  {
    path: "/locations/",
    component: () => import("@/frontend/pages/locations.vue"),
    children: locationsRoutes,
  },
  // A shop UEX lists at a place, with everything it sells.
  {
    path: "/shops/:slug/",
    name: "shop",
    component: () => import("@/frontend/pages/shops/[slug].vue"),
    meta: {
      mobileBack: true,
      customTitle: true,
    },
  },
  // The paths the pages shipped under before the section existed. Both are
  // live -- the detail page has long been reachable and every hardpoint
  // on every ship links to it -- so they redirect rather than 404.
  {
    path: "/components/",
    redirect: { name: "components" },
  },
  {
    path: "/components/:slug",
    redirect: (to) => ({ name: "component", params: { slug: to.params.slug } }),
  },
  {
    path: "/ships/",
    component: () => import("@/frontend/pages/ships.vue"),
    children: shipsRoutes,
    redirect: { name: shipsRoutes[0].name },
    meta: {
      nav: "main",
    },
  },
  {
    path: "/stats/",
    name: "stats",
    component: () => import("@/frontend/pages/stats.vue"),
    meta: {
      title: "stats",
      nav: "main",
    },
  },
  {
    path: "/fleets/",
    component: () => import("@/frontend/pages/fleets.vue"),
    children: fleetsRoutes,
    meta: {
      nav: "main",
    },
  },
  {
    path: "/calendar/",
    name: "calendar",
    component: () => import("@/frontend/pages/calendar.vue"),
    meta: {
      title: "calendar",
      needsAuthentication: true,
      mobileBack: true,
    },
  },
  {
    path: "/events/",
    name: "events",
    component: () => import("@/frontend/pages/events.vue"),
    meta: {
      needsAuthentication: true,
    },
  },
  {
    path: "/loadouts/",
    name: "loadouts",
    component: () => import("@/frontend/pages/loadouts.vue"),
    meta: {
      title: "loadouts",
      nav: "main",
    },
  },
  {
    path: "/images/",
    name: "images",
    component: () => import("@/frontend/pages/images.vue"),
    meta: {
      title: "images",
      nav: "main",
    },
  },
  // Where the page lived until the Vue 3 migration; external link lists still
  // point here. The server answers it too, for a link opened cold.
  {
    path: "/trade-routes/",
    redirect: { name: "trade-routes" },
  },
  {
    path: "/tools/",
    component: () => import("@/frontend/pages/tools.vue"),
    children: toolsRoutes,
    redirect: { name: toolsRoutes[0].name },
    meta: {
      nav: "main",
    },
  },
  {
    path: "/friends/",
    component: () => import("@/frontend/pages/friends.vue"),
    children: friendsRoutes,
    meta: {
      title: "friends",
      needsAuthentication: true,
      nav: "sub",
      mobileBack: true,
    },
  },
  {
    path: "/friends/:tab+",
    redirect: { name: "friends" },
  },
  // The list used to live under settings, and the links somebody was sent from
  // there still land on the tab they named.
  ...(["incoming", "outgoing", "ignored"].map((tab) => ({
    path: `/settings/friends/${tab}/`,
    redirect: { name: `friends-${tab}` },
  })) as RouteRecordRaw[]),
  {
    path: "/settings/friends/:tab*",
    redirect: { name: "friends" },
  },
  {
    path: "/notifications/",
    name: "notifications",
    component: () => import("@/frontend/pages/notifications.vue"),
    meta: {
      title: "notifications",
      needsAuthentication: true,
      nav: "sub",
      mobileBack: true,
    },
  },
  {
    path: "/squad/",
    name: "squad",
    component: () => import("@/frontend/pages/squad.vue"),
    meta: {
      title: "squad",
      needsAuthentication: true,
      nav: "sub",
      mobileBack: true,
    },
  },
  {
    path: "/cart/",
    name: "cart",
    component: () => import("@/frontend/pages/cart/index.vue"),
    meta: {
      title: "cart",
      needsAuthentication: true,
      mobileBack: true,
      backgroundImage: "bg-5",
    },
  },
  {
    path: "/raffles/",
    name: "raffles",
    component: () => import("@/frontend/pages/raffles/[id].vue"),
    meta: {
      title: "raffles",
      backgroundImage: "bg-5",
    },
  },
  {
    path: "/raffle-claims/:token/",
    name: "raffle-claim",
    component: () => import("@/frontend/pages/raffle-claims/[token].vue"),
    meta: {
      title: "raffleClaim",
      backgroundImage: "bg-5",
    },
  },
  {
    path: "/raffles/preview/:token/",
    name: "raffle-preview",
    component: () => import("@/frontend/pages/raffles/[id].vue"),
    meta: {
      title: "raffle",
      mobileBack: true,
      backgroundImage: "bg-5",
    },
  },
  {
    path: "/raffles/:id/",
    name: "raffle",
    component: () => import("@/frontend/pages/raffles/[id].vue"),
    meta: {
      title: "raffle",
      mobileBack: true,
      backgroundImage: "bg-5",
    },
  },
  {
    path: "/settings/",
    name: "settings",
    component: () => import("@/frontend/pages/settings.vue"),
    meta: {
      needsAuthentication: true,
      nav: "sub",
    },
    redirect: {
      name: "settings-profile",
    },
    children: settingsRoutes,
  },
  {
    path: "/sign-up/",
    name: "signup",
    component: () => import("@/frontend/pages/signup.vue"),
    meta: {
      hideHeaderSearch: true,
      title: "signUp",
      nav: "sub",
    },
  },
  {
    path: "/sign-up/auth-callback",
    name: "signup-auth-callback",
    component: () => import("@/frontend/pages/auth-callback.vue"),
    meta: {
      hideHeaderSearch: true,
      needsAuthentication: true,
    },
  },
  {
    path: "/login/",
    name: "login",
    component: () => import("@/frontend/pages/login.vue"),
    meta: {
      hideHeaderSearch: true,
      title: "login",
      needsNoAuthentication: true,
      nav: "sub",
    },
  },
  {
    path: "/oauth/authorize/",
    name: "oauth-authorize",
    component: () => import("@/frontend/pages/oauth/authorize.vue"),
    meta: {
      hideHeaderSearch: true,
      needsAuthentication: true,
    },
  },
  {
    path: "/password/request/",
    name: "request-password",
    component: () => import("@/frontend/pages/request-password.vue"),
    meta: {
      hideHeaderSearch: true,
      title: "requestPassword",
    },
  },
  {
    path: "/password/update/:token/",
    name: "change-password",
    component: () => import("@/frontend/pages/change-password.vue"),
    meta: {
      hideHeaderSearch: true,
      title: "changePassword",
    },
  },
  {
    path: "/confirm/:token/",
    name: "confirm",
    component: () => import("@/frontend/pages/confirm.vue"),
    meta: { hideHeaderSearch: true },
  },
  ...VisualTestsRoutes,
  {
    path: "/404/",
    name: "404",
    component: () => import("@/frontend/pages/404.vue"),
    meta: {
      title: "notFound",
      backgroundImage: "bg-404",
    },
  },
  {
    path: "/:pathMatch(.*)*",
    component: () => import("@/frontend/pages/404.vue"),
    meta: {
      title: "notFound",
      backgroundImage: "bg-404",
    },
  },
];
