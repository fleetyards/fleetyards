import { flushPromises } from "@vue/test-utils";
import { BoxGeometry, Group, Mesh, MeshStandardMaterial } from "three";
import { describe, expect, it, vi } from "vitest";
import { effectScope } from "vue";
import { type ContainerLook } from "./containerLooks";
import { useContainerModels } from "./containerModels";

vi.mock("three/examples/jsm/loaders/GLTFLoader.js", () => ({
  GLTFLoader: class {
    loadAsync(url: string) {
      if (url === "/missing.glb") return Promise.reject(new Error("missing"));

      const scene = new Group();
      scene.add(new Mesh(new BoxGeometry(), new MeshStandardMaterial()));

      return Promise.resolve({ scene });
    }
  },
}));

vi.mock("@/shared/components/HoloViewer/gltfLoader", () => ({
  prepareGltfLoader: <Loader>(loader: Loader) => loader,
}));

const partsOf = async (id: string, frameUrl?: string) => {
  const look: ContainerLook = {
    id,
    url: () => Promise.resolve("/missile.glb"),
    frameUrl,
  };
  const scope = effectScope();
  const { models } = scope.run(() => useContainerModels(() => [look]))!;
  await flushPromises();
  scope.stop();

  return models.value[id]?.parts.length;
};

describe("a container model's frame", () => {
  it("is drawn around the item", async () => {
    expect(await partsOf("framed", "/frame.glb")).toBe(2);
  });

  it("is left off without one, or where it does not load", async () => {
    expect(await partsOf("plain")).toBe(1);
    expect(await partsOf("broken", "/missing.glb")).toBe(1);
  });
});
