import { describe, expect, it } from "vitest";
import { type CargoContainer } from "@/services/fyApi";
import { containerLooks, pickContainerLook } from "./containerLooks";

const container = (
  key: string,
  attributes: Partial<CargoContainer> = {},
): CargoContainer => ({
  key,
  name: key,
  size: 8,
  default: false,
  commodities: [],
  holoTextured: { url: `/${key}.glb` } as CargoContainer["holoTextured"],
  ...attributes,
});

const looks = containerLooks([
  container("crate_explosive_8scu"),
  container("crate_gas_8scu", { commodities: ["argon"] }),
  container("crate_metal_8scu", { commodities: ["gold", "tin"] }),
  container("crate_standard_8scu", { default: true }),
  container("crate_zip_8scu"),
  container("crate_metal_32scu", { size: 32, commodities: ["gold"] }),
]);

const id = (size: number, key: string, commodity?: string) =>
  pickContainerLook(looks, size, key, commodity)?.id;

describe("pickContainerLook", () => {
  it("takes what the commodity is hauled in, size by size", () => {
    expect(id(8, "a", "gold")).toBe("crate_metal_8scu");
    expect(id(32, "a", "gold")).toBe("crate_metal_32scu");
  });

  it("takes the size's default for a commodity without one", () => {
    expect(id(8, "a", "medical-supplies")).toBe("crate_standard_8scu");
  });

  it("varies any other cargo among the commonest looks, and never for the same container", () => {
    const picked = Array.from({ length: 40 }, (_, i) => id(8, `c|${i}`));

    expect(new Set(picked)).toEqual(
      new Set(["crate_standard_8scu", "crate_gas_8scu", "crate_metal_8scu"]),
    );
    expect(id(8, "c|3")).toBe(picked[3]);
  });

  it("falls back to the storage containers, where the size has one", () => {
    expect(id(4, "a", "gold")).toBe("stor-all-4-scu-self-storage-container");
    expect(id(16, "a")).toBeUndefined();
  });

  it("knows where the model is", async () => {
    expect(await pickContainerLook(looks, 32, "a")?.url()).toBe(
      "/crate_metal_32scu.glb",
    );
  });
});
