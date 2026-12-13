import { describe, expect, it } from "vitest";
import { SCU_UNIT } from "./constants";
import { stackContainers } from "./stacking";

type Box = {
  position: [number, number, number];
  dimensions: [number, number, number];
};

const overlaps = (a: Box, b: Box) =>
  [0, 1, 2].every(
    (axis) =>
      Math.abs(a.position[axis] - b.position[axis]) <
      (a.dimensions[axis] + b.dimensions[axis]) / 2 - 1e-6,
  );

const load = [
  { size: 32, quantity: 5, commodity: "gold", label: "Gold" },
  { size: 8, quantity: 1, commodity: "gold", label: "Gold" },
  { size: 1, quantity: 3, label: "Gear" },
  { size: 4, quantity: 7, commodity: "ore", label: "Ore" },
];

const item = (x: number, y: number, z: number) => ({
  id: "component/pod",
  name: "Pod",
  cells: { x, y, z },
  modelUrl: "pod.glb",
});

describe("stackContainers", () => {
  it("stands an item as itself, in its own shape", () => {
    const pod = item(3, 2, 2);
    const { containers } = stackContainers([
      { size: 12, quantity: 1, item: pod, label: "1" },
    ]);

    expect(containers).toHaveLength(1);
    expect(containers[0].item).toBe(pod);
    expect(containers[0].dimensions).toEqual([
      3 * SCU_UNIT,
      2 * SCU_UNIT,
      2 * SCU_UNIT,
    ]);
  });

  it("stacks an item taller than a stack may grow", () => {
    const { containers } = stackContainers([
      { size: 6, quantity: 1, item: item(1, 1, 6), label: "1" },
    ]);

    expect(containers).toHaveLength(1);
  });

  it("draws every container, none inside another", () => {
    const { containers } = stackContainers(load);

    expect(containers).toHaveLength(16);

    containers.forEach((a, index) => {
      for (const b of containers.slice(index + 1)) {
        expect(overlaps(a, b)).toBe(false);
      }
    });
  });

  it("stands them on the floor, no higher than four SCU", () => {
    const { containers } = stackContainers(load);

    for (const { position, dimensions } of containers) {
      expect(position[1] - dimensions[1] / 2).toBeGreaterThanOrEqual(0);
      expect(position[1] + dimensions[1] / 2).toBeLessThanOrEqual(4 * SCU_UNIT);
    }
  });

  it("keeps each label to one stack and its commodity with it", () => {
    const { containers, stacks } = stackContainers(load);

    expect(stacks.map(({ label }) => label).sort()).toEqual([
      "Gear",
      "Gold",
      "Ore",
    ]);
    expect(
      containers.filter(({ commodity }) => commodity === "gold"),
    ).toHaveLength(6);
  });

  it("keeps the colour a container is asked for", () => {
    const { containers } = stackContainers([
      { size: 8, quantity: 2, commodity: "gold", color: "#ffb74d", label: "1" },
      { size: 4, quantity: 1, label: "2" },
    ]);

    expect(containers.map(({ size, color }) => [size, color])).toEqual([
      [8, "#ffb74d"],
      [8, "#ffb74d"],
      [4, undefined],
    ]);
  });

  it("stands an unlabelled load as one square stack, not a row", () => {
    const { containers, stacks } = stackContainers([
      { size: 8, quantity: 20 },
      { size: 1, quantity: 10 },
    ]);

    const reach = (axis: 0 | 2) =>
      Math.max(
        ...containers.map((c) => c.position[axis] + c.dimensions[axis] / 2),
      ) -
      Math.min(
        ...containers.map((c) => c.position[axis] - c.dimensions[axis] / 2),
      );

    expect(stacks).toEqual([]);
    expect(containers).toHaveLength(30);
    expect(reach(0) / reach(2)).toBeLessThanOrEqual(1.5);
    expect(reach(2) / reach(0)).toBeLessThanOrEqual(1.5);
  });

  it("has nothing to stack for an empty load", () => {
    expect(stackContainers([])).toEqual({ containers: [], stacks: [] });
  });
});
