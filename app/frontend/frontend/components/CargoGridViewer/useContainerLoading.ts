import type { Material, Mesh, Object3D } from "three";
import { prefersReducedMotion } from "@/shared/components/HoloViewer/reveal";
import { SCU_UNIT, type GridItem } from "./constants";

const DROP_MS = 380;
const STAGGER_MS = 50;
// A large hold is loaded faster rather than for longer.
const LOADING_MS = 3000;
const DROP_HEIGHT = 5 * SCU_UNIT;

export type LoadedContainer = {
  key: string;
  size: number;
  ship: number;
  commodity?: string;
  item?: GridItem;
};

export const dropAt = (elapsed: number) => {
  const time = Math.max(0, Math.min(1, elapsed / DROP_MS));

  return {
    visible: elapsed >= 0,
    height: (1 - time) ** 3 * DROP_HEIGHT,
    opacity: Math.min(1, time * 2.5),
    landed: time === 1,
  };
};

// Faded by materials of its own, as the ones it wears are shared between
// containers. What is drawn elsewhere fades by the group's `opacity`.
const fader = (group: Object3D) => {
  const worn = new Map<Mesh, Mesh["material"]>();
  const own: Material[] = [];

  group.traverse((node) => {
    const mesh = node as Mesh;
    if (!mesh.material || !mesh.visible) return;

    const copy = (material: Material) => {
      const clone = material.clone();
      clone.transparent = true;
      clone.userData.opacity = material.opacity;
      own.push(clone);

      return clone;
    };

    worn.set(mesh, mesh.material);
    mesh.material = Array.isArray(mesh.material)
      ? mesh.material.map(copy)
      : copy(mesh.material);
  });

  return {
    fade: (amount: number) => {
      group.userData.opacity = amount;
      for (const material of own) {
        material.opacity = material.userData.opacity * amount;
      }
    },
    restore: () => {
      delete group.userData.opacity;
      for (const [mesh, material] of worn) mesh.material = material;
      for (const material of own) material.dispose();
    },
  };
};

// Containers new to the load drop into place one after another, in the order
// given; those already there stay. Their groups carry the key as
// `userData.containerKey`.
// They wait, out of sight, until `ready`.
export const useContainerLoading = (
  containers: () => LoadedContainer[],
  ready: () => boolean = () => true,
) => {
  // When each container still on its way starts to drop.
  const drops = new Map<string, LoadedContainer & { start: number }>();
  const groups = new Map<string, Object3D>();
  const faders = new Map<string, ReturnType<typeof fader>>();

  const unfade = (key: string) => {
    faders.get(key)?.restore();
    faders.delete(key);
  };

  const remove = (key: string) => {
    unfade(key);
    drops.delete(key);
  };

  let known = new Set<string>();
  let clock = 0;
  let lookUp = false;

  // The SCU still on its way, by ship.
  const airborne = ref<Record<number, number>>({});

  const countAirborne = () => {
    const counts: Record<number, number> = {};
    for (const { ship, size } of drops.values()) {
      counts[ship] = (counts[ship] ?? 0) + size;
    }
    airborne.value = counts;
  };

  watch(
    containers,
    (load) => {
      const keys = new Set(load.map(({ key }) => key));
      const arrived = load.filter(({ key }) => !known.has(key));
      known = keys;

      for (const key of drops.keys()) {
        if (!keys.has(key)) remove(key);
      }

      if (prefersReducedMotion()) {
        for (const key of drops.keys()) remove(key);
      } else {
        const stagger = Math.min(STAGGER_MS, LOADING_MS / arrived.length);
        arrived.forEach((container, index) => {
          drops.set(container.key, {
            ...container,
            start: clock + index * stagger,
          });
        });
      }

      lookUp = true;
      countAirborne();
    },
    { immediate: true },
  );

  // Draws the load as it is a frame later; `delta` in seconds.
  const step = (scene: Object3D, delta: number) => {
    if (!drops.size) return;

    if (lookUp) {
      for (const key of faders.keys()) unfade(key);
      groups.clear();
      scene.traverse((node) => {
        const key = node.userData.containerKey as string | undefined;
        if (key) groups.set(key, node);
      });
    }

    // The canvas may draw before the containers have joined the scene.
    if (lookUp) {
      if (![...drops.keys()].every((key) => groups.has(key))) return;
      lookUp = false;
    }

    if (!ready()) {
      for (const key of drops.keys()) {
        const group = groups.get(key);
        if (group) group.visible = false;
      }
      return;
    }

    // Capped, so a slow first frame does not swallow the first drops.
    clock += Math.min(delta, 1 / 20) * 1000;

    let landed = false;

    for (const [key, { start }] of drops) {
      const drop = dropAt(clock - start);
      const group = groups.get(key);

      if (group) {
        group.visible = drop.visible;
        group.position.y = drop.height;

        if (drop.visible && drop.opacity < 1) {
          if (!faders.has(key)) faders.set(key, fader(group));
          faders.get(key)?.fade(drop.opacity);
        } else {
          unfade(key);
        }
      }

      if (drop.landed) {
        remove(key);
        landed = true;
      }
    }

    if (landed) countAirborne();
    if (!drops.size) groups.clear();
  };

  // A scene built afresh has groups of its own.
  const refresh = () => {
    lookUp = true;
  };

  return { airborne: readonly(airborne), step, refresh };
};
