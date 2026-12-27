import { mount, flushPromises } from "@vue/test-utils";
import { Plugin } from "vue";
import { createTestingPinia, TestingOptions } from "@pinia/testing";
import { VueQueryPlugin } from "@tanstack/vue-query";
import { createRouter, createWebHashHistory, type Router } from "vue-router";

const createPinia = (newState: TestingOptions["initialState"]) =>
  createTestingPinia({
    initialState: {
      user: { user: { id: 1, email: "", enabledFeatures: [] } },
      apps: { apps: [{ namespace: "classroom_screen", color: "#fff" }] },
      ...newState,
    },
  });

const isVueRouter = (plugin: Plugin): plugin is Router => {
  return (plugin as Router).push !== undefined;
};

const router = createRouter({
  history: createWebHashHistory(),
  routes: [
    {
      path: "/",
      name: "home",
      component: () => import("@/frontend/pages/index.vue"),
    },
    {
      path: "/compare/",
      name: "compare",
      component: () => import("@/frontend/pages/compare/ships.vue"),
    },
    {
      path: "/loadouts/",
      name: "loadouts",
      component: () => import("@/frontend/pages/loadouts.vue"),
    },
  ],
});

// eslint-disable-next-line @typescript-eslint/no-explicit-any
export const mountWithDefaults = async <C extends new (...args: any) => any>(
  component: C,
  params?: {
    props?: InstanceType<C>["$props"];
    /**
     * Listeners and attributes the component does not declare, such as events
     * that fall through to its root.
     */
    attrs?: Record<string, unknown>;
    slots?: InstanceType<C>["$slots"];
    initialState?: TestingOptions["initialState"];
    plugins?: Plugin[];
    /**
     * Renders into the document rather than a detached node. Needed by anything
     * asserting on focus: `HTMLElement.focus()` does nothing for an element
     * that is not in the document, so the assertion sees `<body>` and reads as
     * a component that never moved focus at all.
     */
    attachTo?: Element | string;
  },
) => {
  // Do not redefine vue-router
  const hasVueRouter = params?.plugins?.some((plugin) => isVueRouter(plugin));
  const withRouter = !hasVueRouter ? [router] : [];

  const wrapper = mount(component, {
    props: params?.props,
    attrs: params?.attrs,
    slots: params?.slots,
    attachTo: params?.attachTo,
    global: {
      plugins: [
        createPinia(params?.initialState || {}),
        VueQueryPlugin,
        ...withRouter,
        ...(params?.plugins || []),
      ],
      directives: {
        Tooltip: {}, // Tooltip matches v-tooltip
      },
    },
  });
  await flushPromises(); // Wait for promises to resolve
  return wrapper;
};
