import { mount } from "@vue/test-utils";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { defineComponent, h, nextTick, ref } from "vue";
import { usePageFade } from "./usePageFade";

const animate = vi.fn();

const stubReducedMotion = (matches: boolean) =>
  vi.stubGlobal("matchMedia", () => ({
    matches,
    addEventListener: vi.fn(),
    removeEventListener: vi.fn(),
  }));

const mountPage = () => {
  const key = ref("/ships");
  const other = ref(0);

  mount(
    defineComponent({
      setup() {
        const page = ref<HTMLElement | null>(null);

        usePageFade(page, () => key.value);

        return () => [
          h("section", {
            ref: page,
            "data-other": other.value,
            onVnodeMounted: ({ el }) =>
              Object.assign(el as object, { animate }),
          }),
        ];
      },
    }),
  );

  return { key, other };
};

describe("usePageFade", () => {
  beforeEach(() => {
    animate.mockClear();
    stubReducedMotion(false);
  });

  it("fades the page in when its key changes", async () => {
    const { key } = mountPage();

    key.value = "/hangar";
    await nextTick();

    expect(animate).toHaveBeenCalledOnce();
  });

  it("stays still while the page is the same one", async () => {
    const { other } = mountPage();

    other.value += 1;
    await nextTick();

    expect(animate).not.toHaveBeenCalled();
  });

  it("stays still when motion is reduced", async () => {
    stubReducedMotion(true);

    const { key } = mountPage();

    key.value = "/hangar";
    await nextTick();

    expect(animate).not.toHaveBeenCalled();
  });
});
