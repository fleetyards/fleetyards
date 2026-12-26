import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { enableAutoUnmount, flushPromises } from "@vue/test-utils";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import BaseTable from "@/shared/components/base/Table/index.vue";
import ImagesList from "./List.vue";

const server = vi.hoisted(() => ({
  images: [] as { id: string; name: string }[],
  failDestroy: false,
}));

vi.mock("@/services/axiosAdminClient", () => ({
  axiosClient: async ({ url, method }: { url: string; method: string }) => {
    if (method === "DELETE") {
      if (server.failDestroy) throw new Error("nope");

      server.images = server.images.filter(({ id }) => !url.endsWith(id));

      return undefined;
    }

    return { items: [...server.images], meta: {} };
  },
}));

const confirmed = vi.hoisted(() => ({
  run: undefined as (() => unknown) | undefined,
}));

vi.mock("@/shared/composables/useAppNotifications", () => ({
  useAppNotifications: () => ({
    displayAlert: vi.fn(),
    displayConfirm: ({ onConfirm }: { onConfirm: () => unknown }) => {
      confirmed.run = onConfirm;
    },
  }),
}));

vi.mock("@/shared/composables/useMobile", async () => {
  const { ref } = await import("vue");

  return { useMobile: () => ref(false) };
});

vi.mock("@/shared/components/ViewImage/index.vue", () => ({
  default: { name: "ViewImage", template: "<div />" },
}));

enableAutoUnmount(afterEach);

const dates = {
  createdAt: "2026-01-01T00:00:00Z",
  updatedAt: "2026-01-01T00:00:00Z",
};

const IMAGES = [
  { id: "image-1", name: "one.png", ...dates },
  { id: "image-2", name: "two.png", ...dates },
];

type Wrapper = Awaited<ReturnType<typeof mountWithDefaults>>;

const mountList = () => mountWithDefaults(ImagesList);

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

describe("AdminImagesList", () => {
  beforeEach(() => {
    server.images = [...IMAGES];
    server.failDestroy = false;
    confirmed.run = undefined;
  });

  it("drops a deleted image from the selection and keeps the rest", async () => {
    const wrapper = await mountList();

    await selectAll(wrapper);
    expect(selectedIds(wrapper)).toEqual(["image-1", "image-2"]);

    await destroyFirst(wrapper);

    expect(wrapper.text()).not.toContain("one.png");
    expect(selectedIds(wrapper)).toEqual(["image-2"]);
  });

  it("keeps an image selected when deleting it fails", async () => {
    const wrapper = await mountList();

    await selectAll(wrapper);
    server.failDestroy = true;
    await destroyFirst(wrapper);

    expect(selectedIds(wrapper)).toEqual(["image-1", "image-2"]);
  });
});
