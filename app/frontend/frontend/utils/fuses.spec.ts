import { describe, expect, it } from "vitest";
import type { Hardpoint } from "@/services/fyApi";
import { summarizeFuses } from "./fuses";

const relay = (slots?: number, hardpoints?: Hardpoint[]) =>
  ({
    category: "relay",
    component: { typeData: slots ? { fuses: { slots } } : undefined },
    hardpoints,
  }) as unknown as Hardpoint;

describe("summarizeFuses", () => {
  it("adds up the slots of every relay, nested ones included", () => {
    const module = {
      category: "module",
      hardpoints: [relay(1)],
    } as unknown as Hardpoint;

    expect(summarizeFuses([relay(3), relay(2), module])).toEqual({
      relays: 3,
      slots: 6,
    });
  });

  it("leaves out a relay without fuses and parts that are no relay", () => {
    const other = {
      category: "cooler",
      component: { typeData: { fuses: { slots: 4 } } },
    } as unknown as Hardpoint;

    expect(summarizeFuses([relay(), other])).toEqual({ relays: 0, slots: 0 });
    expect(summarizeFuses(undefined)).toEqual({ relays: 0, slots: 0 });
  });
});
