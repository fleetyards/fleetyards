import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { effectScope, nextTick, ref } from "vue";
import { DRAW_MS, useDrawIn } from "./useDrawIn";

let scrolledTo: (isIntersecting: boolean) => void = () => {};
const observe = vi.fn();
const disconnect = vi.fn();

const stubObserver = () =>
  vi.stubGlobal(
    "IntersectionObserver",
    class {
      constructor(callback: (entries: { isIntersecting: boolean }[]) => void) {
        scrolledTo = (isIntersecting) => callback([{ isIntersecting }]);
      }
      observe = observe;
      disconnect = disconnect;
    },
  );

const scope = () => effectScope();

const run = (owner = scope()) =>
  owner.run(() => useDrawIn(ref(document.createElement("div"))))!;

describe("useDrawIn", () => {
  beforeEach(() => {
    vi.useFakeTimers();
    vi.stubGlobal("matchMedia", () => ({ matches: false }));
  });

  afterEach(() => {
    vi.useRealTimers();
    vi.unstubAllGlobals();
    vi.clearAllMocks();
  });

  it("waits to be seen, draws once and is done", async () => {
    stubObserver();
    const { waiting, drawing } = run();
    await nextTick();

    expect([waiting.value, drawing.value]).toEqual([true, false]);

    scrolledTo(false);
    expect(drawing.value).toBe(false);

    scrolledTo(true);
    expect([waiting.value, drawing.value]).toEqual([false, true]);
    expect(disconnect).toHaveBeenCalled();

    vi.advanceTimersByTime(DRAW_MS);
    expect([waiting.value, drawing.value]).toEqual([false, false]);
  });

  it("simply stands there where motion is unwanted", () => {
    stubObserver();
    vi.stubGlobal("matchMedia", () => ({ matches: true }));

    expect(run().waiting.value).toBe(false);
  });

  it("simply stands there where scrolling cannot be watched", () => {
    vi.stubGlobal("IntersectionObserver", undefined);

    expect(run().waiting.value).toBe(false);
  });

  it("stops watching with its owner", async () => {
    stubObserver();
    const owner = scope();
    run(owner);
    await nextTick();
    owner.stop();

    expect(disconnect).toHaveBeenCalled();
  });
});
