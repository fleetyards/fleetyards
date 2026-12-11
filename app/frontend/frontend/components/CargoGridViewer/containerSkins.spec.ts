import { describe, expect, it } from "vitest";
import { buildSkinnedContainer, groupSkins, pickLook } from "./containerSkins";

describe("groupSkins", () => {
  it("reads a size's looks from the file names", () => {
    expect(
      groupSkins({
        "/images/containers/8-default-top.webp": "top",
        "/images/containers/8-default-side.webp": "side",
        "/images/containers/8-default-end.webp": "end",
      }),
    ).toEqual({ 8: { default: { top: "top", side: "side", end: "end" } } });
  });

  it("leaves out a look with a face missing", () => {
    expect(
      groupSkins({ "/images/containers/8-default-top.webp": "top" }),
    ).toEqual({});
  });
});

describe("pickLook", () => {
  const looks = ["default", "gold", "titanium"];

  it("takes the commodity's own look", () => {
    expect(pickLook(looks, "a", "gold")).toBe("gold");
  });

  it("varies from container to container, and never for the same one", () => {
    const picked = Array.from({ length: 30 }, (_, i) =>
      pickLook(looks, `container-${i}`, "medical-supplies"),
    );

    expect(new Set(picked)).toEqual(new Set(looks));
    expect(pickLook(looks, "container-3")).toBe(picked[3]);
  });
});

describe("buildSkinnedContainer", () => {
  it.each([1, 2, 4, 8, 16, 24, 32])(
    "draws a %d SCU container as in the game",
    (size) => {
      expect(buildSkinnedContainer(size, [1, 1, 1], "a")).toBeDefined();
    },
  );

  it("has no pictures of a size the game does not have", () => {
    expect(buildSkinnedContainer(3, [1, 1, 1], "a")).toBeUndefined();
  });

  it("turns a container that stands across", () => {
    const mesh = buildSkinnedContainer(2, [1.25, 1.25, 2.5], "a")!;

    expect(mesh.rotation.y).toBeCloseTo(Math.PI / 2);
    expect(mesh.geometry.parameters.width).toBe(2.5);
  });
});
