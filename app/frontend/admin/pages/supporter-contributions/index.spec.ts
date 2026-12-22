import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { enableAutoUnmount, flushPromises } from "@vue/test-utils";
import { createMemoryHistory, createRouter } from "vue-router";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import BaseTable from "@/shared/components/base/Table/index.vue";
import ContributionsPage from "./index.vue";

const server = vi.hoisted(() => ({
  contributions: [] as { id: string; name: string }[],
  failDestroy: false,
}));

vi.mock("@/services/axiosAdminClient", () => ({
  axiosClient: async ({ url, method }: { url: string; method: string }) => {
    if (method === "DELETE") {
      if (server.failDestroy) throw new Error("nope");

      server.contributions = server.contributions.filter(
        ({ id }) => !url.endsWith(id),
      );

      return undefined;
    }

    return { items: [...server.contributions], meta: {} };
  },
}));

const confirmed = vi.hoisted(() => ({
  run: undefined as (() => unknown) | undefined,
}));

vi.mock("@/shared/composables/useAppNotifications", () => ({
  useAppNotifications: () => ({
    displayAlert: vi.fn(),
    displayInfo: vi.fn(),
    displaySuccess: vi.fn(),
    displayConfirm: ({ onConfirm }: { onConfirm: () => unknown }) => {
      confirmed.run = onConfirm;
    },
  }),
}));

vi.mock("@/shared/composables/useMobile", async () => {
  const { ref } = await import("vue");

  return { useMobile: () => ref(false) };
});

vi.mock("@/admin/components/SupporterContributions/Stats/index.vue", () => ({
  default: { name: "Stats", template: "<div />" },
}));

vi.mock(
  "@/admin/components/SupporterContributions/MonthlyChart/index.vue",
  () => ({ default: { name: "MonthlyChart", template: "<div />" } }),
);

vi.mock(
  "@/admin/components/SupporterContributions/DailyChart/index.vue",
  () => ({ default: { name: "DailyChart", template: "<div />" } }),
);

enableAutoUnmount(afterEach);

const attributes = {
  amountCents: 500,
  currency: "EUR",
  source: "patreon",
  startedAt: "2026-01-01T00:00:00Z",
  updatedAt: "2026-01-01T00:00:00Z",
};

const CONTRIBUTIONS = [
  { id: "contribution-1", name: "one", ...attributes },
  { id: "contribution-2", name: "two", ...attributes },
];

type Wrapper = Awaited<ReturnType<typeof mountWithDefaults>>;

const page = { template: "<div />" };

const mountList = async () => {
  const router = createRouter({
    history: createMemoryHistory(),
    routes: [
      { path: "/", component: page },
      { path: "/goals", name: "admin-funding-goals", component: page },
      {
        path: "/create",
        name: "admin-supporter-contribution-create",
        component: page,
      },
      {
        path: "/:id/edit",
        name: "admin-supporter-contribution-edit",
        component: page,
      },
    ],
  });
  await router.push("/");

  return mountWithDefaults(ContributionsPage, { plugins: [router] });
};

const selectedIds = (wrapper: Wrapper) =>
  (wrapper.findComponent(BaseTable).props() as { selected: string[] }).selected;

const selectAll = async (wrapper: Wrapper) => {
  for (const checkbox of wrapper.findAll('input[name="item"]')) {
    await checkbox.setValue(true);
  }
};

const destroyFirst = async (wrapper: Wrapper) => {
  await wrapper
    .findAll(".base-table-row button:has(.fa-trash)")[0]
    .trigger("click");
  await Promise.resolve(confirmed.run?.()).catch(() => undefined);
  await flushPromises();
};

describe("AdminSupporterContributionsPage", () => {
  beforeEach(() => {
    document.body.innerHTML =
      '<div id="header-left"></div><div id="header-right"></div>';
    server.contributions = [...CONTRIBUTIONS];
    server.failDestroy = false;
    confirmed.run = undefined;
  });

  it("drops a deleted contribution from the selection and keeps the rest", async () => {
    const wrapper = await mountList();

    await selectAll(wrapper);
    expect(selectedIds(wrapper)).toEqual(["contribution-1", "contribution-2"]);

    await destroyFirst(wrapper);

    expect(wrapper.text()).not.toContain("one");
    expect(selectedIds(wrapper)).toEqual(["contribution-2"]);
  });

  it("keeps a contribution selected when deleting it fails", async () => {
    const wrapper = await mountList();

    await selectAll(wrapper);
    server.failDestroy = true;
    await destroyFirst(wrapper);

    expect(selectedIds(wrapper)).toEqual(["contribution-1", "contribution-2"]);
  });
});
