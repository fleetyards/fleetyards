import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { enableAutoUnmount, flushPromises } from "@vue/test-utils";
import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { type ModelExtended } from "@/services/fyAdminApi";
import InlineEditableList from "@/shared/components/InlineEditableList/index.vue";
import ImagesPage from "./images.vue";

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

enableAutoUnmount(afterEach);

const IMAGES = [
  { id: "image-1", name: "one.png" },
  { id: "image-2", name: "two.png" },
];

type Wrapper = Awaited<ReturnType<typeof mountWithDefaults>>;

const mountList = () =>
  mountWithDefaults(ImagesPage, {
    props: { model: { id: "model-1" } as ModelExtended },
  });

const selectedIds = (wrapper: Wrapper) =>
  (
    wrapper.findComponent(InlineEditableList).vm as unknown as {
      selected: string[];
    }
  ).selected;

const selectAll = async (wrapper: Wrapper) => {
  for (const checkbox of wrapper.findAll('input[name="item"]')) {
    await checkbox.setValue(true);
  }
};

const destroyFirst = async (wrapper: Wrapper) => {
  await wrapper.findAll("[data-test='destroy']")[0].trigger("click");
  await Promise.resolve(confirmed.run?.()).catch(() => undefined);
  await flushPromises();
};

describe("AdminModelImagesPage", () => {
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
});
