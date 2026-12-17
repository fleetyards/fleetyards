import { mountWithDefaults } from "@/shared/utils/TestUtils";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { flushPromises } from "@vue/test-utils";
import type { ModelPaint } from "@/services/fyAdminApi";
import Component from "./index.vue";

const mutateAsync = vi.fn();

vi.mock("@/services/fyAdminApi", async (importOriginal) => ({
  ...(await importOriginal<typeof import("@/services/fyAdminApi")>()),
  useUpdateModelPaint: () => ({
    mutateAsync,
    isPending: { value: false },
  }),
}));

// The real input uploads through DirectUpload; the modal only cares about the
// field it is bound to and the signed id it hands back.
vi.mock("@/shared/components/base/FormFileInput/index.vue", () => ({
  default: {
    name: "FormFileInput",
    props: ["modelValue", "file", "name", "translationKey"],
    emits: ["update:modelValue"],
    render: () => null,
  },
}));

const paint = {
  id: "8d0e3c7a-0000-4000-8000-000000000001",
  name: "Nightbreak",
  media: {
    angledViewColored: {
      name: "flight_angled_colored.webp",
      url: "https://example.invalid/flight_angled_colored.webp",
    },
  },
} as unknown as ModelPaint;

beforeEach(() => {
  mutateAsync.mockReset();
  mutateAsync.mockResolvedValue(paint);
});

const mountModal = () => mountWithDefaults(Component, { props: { paint } });

const input = (wrapper: Awaited<ReturnType<typeof mountModal>>, name: string) =>
  wrapper
    .findAllComponents({ name: "FormFileInput" })
    .find((field) => field.props("name") === name)!;

describe("ModelPaintViewsModal", () => {
  it("offers every view of every pose, with the paint's own file", async () => {
    const wrapper = await mountModal();

    expect(wrapper.findAllComponents({ name: "FormFileInput" })).toHaveLength(
      48,
    );
    expect(input(wrapper, "paint-angledViewColored").props("file")).toEqual(
      paint.media.angledViewColored,
    );
    expect(input(wrapper, "paint-landedRearViewColored").exists()).toBe(true);
  });

  it("sends only the views that were changed", async () => {
    const wrapper = await mountModal();

    input(wrapper, "paint-landedTopViewColored").vm.$emit(
      "update:modelValue",
      "signed-landed-top",
    );
    input(wrapper, "paint-angledViewColored").vm.$emit(
      "update:modelValue",
      null,
    );
    await flushPromises();

    await wrapper.find("form#model-paint-views").trigger("submit");
    await flushPromises();

    expect(mutateAsync).toHaveBeenCalledWith({
      id: paint.id,
      data: {
        landedTopViewColored: "signed-landed-top",
        angledViewColored: null,
      },
    });
  });
});
