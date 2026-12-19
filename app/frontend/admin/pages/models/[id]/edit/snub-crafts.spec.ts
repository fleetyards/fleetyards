import { describe, it, expect, vi, beforeEach } from "vitest";
import { mount, flushPromises } from "@vue/test-utils";
import { VueQueryPlugin } from "@tanstack/vue-query";
import { createPinia } from "pinia";
import type { ModelExtended } from "@/services/fyAdminApi";

const updateSnubCraft = vi.hoisted(() => vi.fn(() => Promise.resolve({})));

vi.mock("@/services/fyAdminApi", async () => {
  const { ref } = await import("vue");
  const mutation = (fn: (...args: unknown[]) => Promise<unknown>) => () => ({
    mutateAsync: fn,
  });
  const noop = () => Promise.resolve({});

  return {
    useListModelSnubCrafts: () => ({
      data: ref({
        items: [
          {
            id: "craft-1",
            snubCraftId: "mpuv",
            snubCraft: { id: "mpuv", name: "MPUV" },
            modelModuleId: "module-1p",
            modelModule: { id: "module-1p", name: "MPUV-1P Module" },
          },
        ],
      }),
      isLoading: ref(false),
    }),
    useCreateModelSnubCraft: mutation(noop),
    useUpdateModelSnubCraft: mutation(updateSnubCraft),
    useDestroyModelSnubCraft: mutation(noop),
    getListModelSnubCraftsQueryKey: () => ["model-snub-crafts"],
  };
});

vi.mock("@/shared/composables/useI18n", () => ({
  useI18n: () => ({ t: (key: string) => key }),
}));

vi.mock("@/shared/composables/usePagination", async () => {
  const { ref } = await import("vue");

  return {
    usePagination: () => ({
      page: ref(1),
      perPage: ref("24"),
      updatePerPage: vi.fn(),
    }),
  };
});

vi.mock("@/shared/components/InlineEditableList/index.vue", () => ({
  default: {
    name: "InlineEditableList",
    props: ["items"],
    emits: ["start-edit", "save-edit"],
    setup: (_props: unknown, { expose }: { expose: (v: object) => void }) =>
      expose({ editingId: "craft-1", finishEdit: () => {} }),
    template: `<div><slot name="display" :item="items[0]" /><slot name="edit" /></div>`,
  },
}));

vi.mock("@/admin/components/base/ModelSelect/index.vue", () => ({
  default: {
    name: "ModelSelect",
    props: ["modelValue"],
    emits: ["update:modelValue"],
    template: "<div />",
  },
}));

vi.mock("@/admin/components/base/ModelModuleSelect/index.vue", () => ({
  default: {
    name: "ModelModuleSelect",
    props: ["modelValue", "modelId"],
    emits: ["update:modelValue"],
    template: "<div />",
  },
}));

vi.mock("@/shared/components/Paginator/index.vue", () => ({
  default: { name: "Paginator", template: "<div />" },
}));

import SnubCraftsPage from "./snub-crafts.vue";

const startEdit = async () => {
  const wrapper = mount(SnubCraftsPage, {
    props: { model: { id: "idris" } as ModelExtended },
    global: {
      plugins: [createPinia(), VueQueryPlugin],
      stubs: { Btn: true, Heading: true },
    },
  });
  const list = wrapper.findComponent({ name: "InlineEditableList" });
  list.vm.$emit("start-edit", (list.props("items") as unknown[])[0]);
  await flushPromises();

  const save = async () => {
    list.vm.$emit("save-edit");
    await flushPromises();
  };

  return { wrapper, save };
};

describe("AdminModelEditSnubCraftsPage", () => {
  beforeEach(() => updateSnubCraft.mockClear());

  it("names the module a craft comes with and offers the craft's modules", async () => {
    const { wrapper } = await startEdit();

    expect(wrapper.text()).toContain("MPUV-1P Module");
    expect(
      wrapper.findComponent({ name: "ModelModuleSelect" }).props(),
    ).toEqual({ modelValue: "module-1p", modelId: "mpuv" });
  });

  it("saves the module picked, and none once it is cleared", async () => {
    const { wrapper, save } = await startEdit();
    const select = wrapper.findComponent({ name: "ModelModuleSelect" });

    select.vm.$emit("update:modelValue", "module-1c");
    await save();
    select.vm.$emit("update:modelValue", undefined);
    await save();

    expect(updateSnubCraft.mock.calls).toEqual([
      [
        {
          id: "craft-1",
          data: { snubCraftId: "mpuv", modelModuleId: "module-1c" },
        },
      ],
      [{ id: "craft-1", data: { snubCraftId: "mpuv", modelModuleId: null } }],
    ]);
  });

  it("drops the module when another craft is picked, not when the same one is", async () => {
    const { wrapper, save } = await startEdit();
    const select = wrapper.findComponent({ name: "ModelSelect" });

    select.vm.$emit("update:modelValue", "mpuv");
    await save();
    select.vm.$emit("update:modelValue", "pisces");
    await save();

    expect(
      updateSnubCraft.mock.calls.map(
        ([call]: unknown[]) => (call as { data: unknown }).data,
      ),
    ).toEqual([
      { snubCraftId: "mpuv", modelModuleId: "module-1p" },
      { snubCraftId: "pisces", modelModuleId: null },
    ]);
  });
});
