import { describe, expect, it } from "vitest";
import {
  sameSavedQuery,
  sanitizeSavedQuery,
  serializeSavedQuery,
} from "@/shared/utils/SavedFilters";

describe("sanitizeSavedQuery", () => {
  it("keeps the keys the list accepts and its sort", () => {
    const { query, dropped } = sanitizeSavedQuery(
      "nameCont=Arrow&manufacturerIn=rsi&manufacturerIn=anvl&s=name+asc",
      ["nameCont", "manufacturerIn"],
    );

    expect(query).toEqual({
      nameCont: "Arrow",
      manufacturerIn: ["rsi", "anvl"],
      s: "name asc",
    });
    expect(dropped).toBe(0);
  });

  it("drops and counts keys the list no longer accepts", () => {
    const { query, dropped } = sanitizeSavedQuery(
      "nameCont=Arrow&renamedEq=true&gone=1",
      ["nameCont"],
    );

    expect(query).toEqual({ nameCont: "Arrow" });
    expect(dropped).toBe(2);
  });

  it("hands a single list value back as a list", () => {
    const { query } = sanitizeSavedQuery("manufacturerIn=rsi", [
      "manufacturerIn",
    ]);

    expect(query).toEqual({ manufacturerIn: ["rsi"] });
  });

  it("reads an empty saved query as no filter", () => {
    expect(sanitizeSavedQuery("", ["nameCont"])).toEqual({
      query: {},
      dropped: 0,
    });
  });
});

describe("serializeSavedQuery", () => {
  it("round-trips through sanitizing", () => {
    const saved = serializeSavedQuery({
      manufacturerIn: ["rsi", "anvl"],
      nameCont: "Mercury Star Runner",
    });

    expect(
      sanitizeSavedQuery(saved, ["manufacturerIn", "nameCont"]).query,
    ).toEqual({
      manufacturerIn: ["rsi", "anvl"],
      nameCont: "Mercury Star Runner",
    });
  });
});

describe("sameSavedQuery", () => {
  it("ignores key order, list order and a one-item list", () => {
    expect(
      sameSavedQuery(
        { manufacturerIn: ["anvl", "rsi"], nameCont: "Arrow" },
        { nameCont: "Arrow", manufacturerIn: ["rsi", "anvl"] },
      ),
    ).toBe(true);
    expect(
      sameSavedQuery({ manufacturerIn: "rsi" }, { manufacturerIn: ["rsi"] }),
    ).toBe(true);
  });

  it("tells different filters apart", () => {
    expect(sameSavedQuery({ nameCont: "Arrow" }, { nameCont: "Hawk" })).toBe(
      false,
    );
    expect(sameSavedQuery({ nameCont: "Arrow" }, {})).toBe(false);
  });
});
