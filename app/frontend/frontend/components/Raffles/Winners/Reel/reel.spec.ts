import { describe, expect, it } from "vitest";
import { buildReel, reelAt, SPIN_MS, STOP } from "./reel";

describe("buildReel", () => {
  it("stops on the winner, who appears nowhere else", () => {
    const reel = buildReel(["ada", "ben", "win", "cleo"], "win");

    expect(reel[STOP]).toBe("win");
    expect(reel.filter((name) => name === "win")).toHaveLength(1);
    expect(reel.length).toBeGreaterThan(STOP + 1);
  });

  it("goes through every other entrant before any comes round again", () => {
    const reel = buildReel(["ada", "ben", "cleo"], "win");

    expect(new Set(reel.slice(0, 3))).toEqual(new Set(["ada", "ben", "cleo"]));
    expect(reel[3]).toBe(reel[0]);
  });

  it("has nothing to spin through without another entrant", () => {
    expect(buildReel(["win"], "win")).toEqual([]);
  });
});

describe("reelAt", () => {
  it("runs from the first name to the winner, slowing down", () => {
    expect(reelAt(0)).toBe(0);
    expect(reelAt(SPIN_MS)).toBe(STOP);
    expect(reelAt(SPIN_MS * 2)).toBe(STOP);
    expect(reelAt(SPIN_MS / 2)).toBeGreaterThan(STOP / 2);
  });
});
