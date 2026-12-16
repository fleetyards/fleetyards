import { createPinia, setActivePinia } from "pinia";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { useLoadoutDraftStore } from "./loadoutDraft";

const draft = {
  fittedModules: { hardpoint_module: "m1" },
  fittedComponents: {},
  craftedComponents: {},
};

beforeEach(() => {
  setActivePinia(createPinia());
  vi.useFakeTimers();
});

afterEach(() => {
  vi.useRealTimers();
});

describe("loadoutDraft", () => {
  it("hands a kept fitting out once, and only for its ship", () => {
    const store = useLoadoutDraftStore();
    store.keep("retaliator", draft);

    expect(store.take("carrack")).toBeUndefined();
    expect(store.take("retaliator")).toEqual(draft);
    expect(store.take("retaliator")).toBeUndefined();
  });

  it("lets a fitting go after a day", () => {
    const store = useLoadoutDraftStore();
    store.keep("retaliator", draft);

    vi.advanceTimersByTime(25 * 60 * 60 * 1000);

    expect(store.take("retaliator")).toBeUndefined();
  });
});
