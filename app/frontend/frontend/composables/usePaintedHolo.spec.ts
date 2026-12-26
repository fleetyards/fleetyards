import { describe, expect, it, vi } from "vitest";
import type { MediaFile } from "@/services/fyApi";

const file = (url: string) => ({ url, size: 1 }) as MediaFile;

const paint = (id: string, texture?: string) => ({
  id,
  media: { holoTexture: texture, holoTextureLite: texture },
});

vi.mock("@/frontend/composables/useFeatures", () => ({
  useFeatures: () => ({ isFeatureEnabled: () => true }),
}));

vi.mock("@/services/fyApi", async (importOriginal) => ({
  ...(await importOriginal<typeof import("@/services/fyApi")>()),
  useModel: () => ({
    data: ref({
      slug: "carrack",
      metrics: { fleetchartOffsetLength: 126 },
      media: { holoTextured: file("/textured.glb") },
    }),
  }),
  useModelPaints: () => ({
    data: ref([
      paint("own", "/own.webp"),
      paint("picked", "/picked.webp"),
      paint("bare"),
    ]),
  }),
}));

const { usePaintedHolo } = await import("./usePaintedHolo");

describe("usePaintedHolo", () => {
  it("shows the ship in the paint picked, and in its own without one", async () => {
    const paintId = ref("picked");
    const holo = usePaintedHolo("carrack", {
      wanted: true,
      paintId,
      ownPaintIds: ["own"],
    });

    expect(holo.value).toMatchObject({ textured: true, paint: "/picked.webp" });

    paintId.value = "";
    await nextTick();
    expect(holo.value?.paint).toBe("/own.webp");
  });

  it("shows nothing for a paint the holo has no maps for", () => {
    const holo = usePaintedHolo("carrack", { wanted: true, paintId: "bare" });

    expect(holo.value).toBeUndefined();
  });

  it("shows nothing until it is asked for", () => {
    expect(usePaintedHolo("carrack", { wanted: false }).value).toBeUndefined();
  });
});
