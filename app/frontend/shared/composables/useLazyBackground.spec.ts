import { mount } from "@vue/test-utils";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { useLazyBackground } from "./useLazyBackground";

type FakeImage = { src: string; onload?: () => void; onerror?: () => void };

describe("useLazyBackground", () => {
  let images: FakeImage[] = [];

  beforeEach(() => {
    images = [];
    vi.stubGlobal(
      "Image",
      class {
        src = "";
        constructor() {
          images.push(this);
        }
      },
    );
    vi.stubGlobal(
      "IntersectionObserver",
      class {
        constructor(
          private callback: (entries: { isIntersecting: boolean }[]) => void,
        ) {}
        observe() {
          this.callback([{ isIntersecting: true }]);
        }
        disconnect() {}
      },
    );
  });

  afterEach(() => {
    vi.unstubAllGlobals();
  });

  const mountImage = async () => {
    const wrapper = mount(
      defineComponent({
        props: { src: { type: String, default: undefined } },
        setup(props) {
          const target = ref<HTMLElement | null>(null);
          useLazyBackground(
            target,
            computed(() => props.src),
          );

          return () => h("div", { ref: target });
        },
      }),
      { props: { src: "/stock.jpg" } },
    );
    await nextTick();

    return wrapper;
  };

  it("ends on the newer picture when the source changes while loading", async () => {
    const wrapper = await mountImage();
    await wrapper.setProps({ src: "/paint.jpg" });

    images[0].onload?.();
    images.at(-1)?.onload?.();

    expect(images.at(-1)?.src).toBe("/paint.jpg");
    expect(wrapper.element.style.backgroundImage).toContain("/paint.jpg");
  });

  it("keeps the newest picture when an older one arrives after it", async () => {
    const wrapper = await mountImage();
    images[0].onload?.();
    await wrapper.setProps({ src: "/first.jpg" });
    await wrapper.setProps({ src: "/second.jpg" });
    const [, first, second] = images;

    second.onload?.();
    first.onload?.();
    images.at(-1)?.onload?.();

    expect(wrapper.element.style.backgroundImage).toContain("/second.jpg");
  });
});
