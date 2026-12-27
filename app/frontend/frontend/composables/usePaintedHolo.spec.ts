import { beforeEach, describe, expect, it, vi } from "vitest";
import type { MediaFile } from "@/services/fyApi";

const file = (url: string) => ({ url, size: 1 }) as MediaFile;

const paint = (id: string, texture?: string) => ({
  id,
  media: {
    holoTexture: texture,
    holoTextureLite: texture?.replace(".webp", "_lite.webp"),
  },
});

const lite = vi.hoisted(() => ({ value: undefined as MediaFile | undefined }));

beforeEach(() => {
  lite.value = file("/textured_lite.glb");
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
      media: {
        holoTextured: file("/textured.glb"),
        holoTexturedLite: lite.value,
      },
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
    const { paintedHolo: holo } = usePaintedHolo("carrack", {
      wanted: true,
      paintId,
      ownPaintIds: ["own"],
    });

    expect(holo.value).toMatchObject({
      textured: true,
      paint: "/picked_lite.webp",
    });

    paintId.value = "";
    await nextTick();
    expect(holo.value?.paint).toBe("/own_lite.webp");
  });

  it("shows nothing for a paint the holo has no maps for", () => {
    const { paintedHolo: holo } = usePaintedHolo("carrack", {
      wanted: true,
      paintId: "bare",
    });

    expect(holo.value).toBeUndefined();
  });

  it("shows nothing until it is asked for", () => {
    const { paintedHolo } = usePaintedHolo("carrack", { wanted: false });

    expect(paintedHolo.value).toBeUndefined();
  });

  it("shows the hull without parts in the lite maps, which fit its atlas", () => {
    const { paintedHolo, paintedHull } = usePaintedHolo("carrack", {
      wanted: true,
      paintId: "picked",
      hull: file("/hull.glb"),
    });

    expect(paintedHull.value).toBe(true);
    expect(paintedHolo.value).toMatchObject({
      path: "/hull.glb",
      paint: "/picked_lite.webp",
    });
  });

  it("leaves the hull out where only the full export's maps are there", () => {
    lite.value = undefined;

    const { paintedHolo, paintedHull } = usePaintedHolo("carrack", {
      wanted: true,
      paintId: "picked",
      hull: file("/hull.glb"),
    });

    expect(paintedHull.value).toBe(false);
    expect(paintedHolo.value).toMatchObject({
      path: "/textured.glb",
      paint: "/picked.webp",
    });
  });
});
