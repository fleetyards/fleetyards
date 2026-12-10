import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { nextTick, ref } from "vue";
import { Group, Mesh, MeshBasicMaterial } from "three";
import {
  type LoadedContainer,
  useContainerLoading,
} from "./useContainerLoading";

const container = (key: string, size = 8): LoadedContainer => ({
  key,
  size,
  ship: 0,
});

const sceneOf = (...keys: string[]) => {
  const scene = new Group();
  keys.forEach((key) => {
    const group = new Group();
    group.userData.containerKey = key;
    scene.add(group);
  });

  return scene;
};

const run = (step: (delta: number) => void, seconds: number) => {
  for (let i = 0; i < seconds * 60; i++) step(1 / 60);
};

describe("useContainerLoading", () => {
  beforeEach(() => vi.stubGlobal("matchMedia", () => ({ matches: false })));
  afterEach(() => vi.unstubAllGlobals());

  it("drops a load into place one container after another", () => {
    const scene = sceneOf("a", "b");
    const { airborne, step } = useContainerLoading(() => [
      container("a"),
      container("b", 2),
    ]);

    expect(airborne.value).toEqual({ 0: 10 });

    step(scene, 1 / 60);
    expect(scene.children[0].position.y).toBeGreaterThan(0);
    expect(scene.children[0].visible).toBe(true);
    expect(scene.children[1].visible).toBe(false);

    run((delta) => step(scene, delta), 1);

    for (const group of scene.children) {
      expect(group.position.y).toBe(0);
      expect(group.visible).toBe(true);
    }
    expect(airborne.value).toEqual({});
  });

  it("fades a container in without touching the material it shares", () => {
    const material = new MeshBasicMaterial({ opacity: 0.6 });
    const scene = sceneOf("a");
    const mesh = new Mesh(undefined, material);
    scene.children[0].add(mesh);
    const { step } = useContainerLoading(() => [container("a")]);

    step(scene, 1 / 60);
    expect(mesh.material).not.toBe(material);
    expect(mesh.material.opacity).toBeLessThan(0.6);
    expect(material.opacity).toBe(0.6);

    run((delta) => step(scene, delta), 1);
    expect(mesh.material).toBe(material);
  });

  it("waits for the containers to join the scene", () => {
    const scene = new Group();
    const { airborne, step } = useContainerLoading(() => [container("a")]);
    run((delta) => step(scene, delta), 1);

    expect(airborne.value).toEqual({ 0: 8 });

    scene.add(...sceneOf("a").children);
    step(scene, 1 / 60);

    expect(scene.children[0].position.y).toBeGreaterThan(0);
  });

  it("keeps a load out of sight until it is ready", () => {
    let ready = false;
    const scene = sceneOf("a");
    const { airborne, step } = useContainerLoading(
      () => [container("a")],
      () => ready,
    );
    run((delta) => step(scene, delta), 1);

    expect(scene.children[0].visible).toBe(false);
    expect(airborne.value).toEqual({ 0: 8 });

    ready = true;
    run((delta) => step(scene, delta), 1);

    expect(scene.children[0].visible).toBe(true);
    expect(airborne.value).toEqual({});
  });

  it("leaves what is already loaded where it is", async () => {
    const load = ref([container("a")]);
    const scene = sceneOf("a", "b");
    const { airborne, step } = useContainerLoading(() => load.value);
    run((delta) => step(scene, delta), 1);

    load.value = [container("a"), container("b", 4)];
    await nextTick();
    step(scene, 1 / 60);

    expect(airborne.value).toEqual({ 0: 4 });
    expect(scene.children[0].position.y).toBe(0);
    expect(scene.children[1].position.y).toBeGreaterThan(0);
  });

  it("forgets a container taken out on its way", async () => {
    const load = ref([container("a")]);
    const { airborne } = useContainerLoading(() => load.value);

    load.value = [];
    await nextTick();

    expect(airborne.value).toEqual({});
  });

  it("loads a thousand containers in a few seconds", () => {
    const keys = Array.from({ length: 1000 }, (_, i) => `c${i}`);
    const scene = sceneOf(...keys);
    const { airborne, step } = useContainerLoading(() =>
      keys.map((key) => container(key)),
    );

    run((delta) => step(scene, delta), 4);

    expect(airborne.value).toEqual({});
  });

  it("puts everything in place at once where motion is unwanted", () => {
    vi.stubGlobal("matchMedia", () => ({ matches: true }));

    expect(useContainerLoading(() => [container("a")]).airborne.value).toEqual(
      {},
    );
  });
});
