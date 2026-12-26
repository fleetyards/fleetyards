import { mount } from "@vue/test-utils";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { useLazyLoad } from "./useLazyLoad";

type FakeImage = { src: string; onload?: () => void; onerror?: () => void };

describe("useLazyLoad", () => {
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
          const { loadedSrc } = useLazyLoad(
            target,
            computed(() => props.src),
          );

          return () => h("div", { ref: target }, loadedSrc.value);
        },
      }),
      { props: { src: "/stock.jpg" } },
    );
    await nextTick();
    await nextTick();

    return wrapper;
  };

  it("ends on the newer picture when the source changes while loading", async () => {
    const wrapper = await mountImage();
    await wrapper.setProps({ src: "/paint.jpg" });

    images[0].onload?.();
    images.at(-1)?.onload?.();

    expect(images.at(-1)?.src).toBe("/paint.jpg");
    await nextTick();

    expect(wrapper.text()).toContain("/paint.jpg");
  });

  it("loads the next picture after one that failed", async () => {
    const wrapper = await mountImage();
    images[0].onerror?.();
    await wrapper.setProps({ src: "/paint.jpg" });

    images.at(-1)?.onload?.();
    await nextTick();

    expect(wrapper.text()).toBe("/paint.jpg");
  });
});
