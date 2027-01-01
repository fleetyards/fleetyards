import { useRafFn } from "@vueuse/core";

// Closer than this on screen, in pixels, pins stand over one another.
const CLOSE = 24;
// The most pins of one stack that are drawn; the rest are counted.
const STACK = 3;

export interface ScreenPin {
  key: string;
  x: number;
  y: number;
}

export interface StackedPin {
  key: string;
  // From 1, the lowest; 0 is not drawn.
  level: number;
  // How many the topmost stands for besides itself.
  more: number;
  // From its own place to the one its stack stands over, in pixels.
  shift: { x: number; y: number };
}

/**
 * Pins over places as they stand on screen: those that would cover each other
 * in one stack, the first in the order given lowest.
 */
export const stackPins = (pins: ScreenPin[]): StackedPin[] => {
  const stacks: (ScreenPin & { members: StackedPin[] })[] = [];

  const stacked = pins.map((pin) => {
    let stack = stacks.find(
      (other) => Math.hypot(other.x - pin.x, other.y - pin.y) < CLOSE,
    );
    if (!stack) {
      stack = { ...pin, members: [] };
      stacks.push(stack);
    }

    const level = stack.members.length < STACK ? stack.members.length + 1 : 0;
    const shift = { x: stack.x - pin.x, y: stack.y - pin.y };
    const member = { key: pin.key, level, more: 0, shift };
    stack.members.push(member);
    return member;
  });

  for (const { members } of stacks) {
    if (members.length > STACK) {
      members[STACK - 1].more = members.length - STACK;
    }
  }

  return stacked;
};

/**
 * Keeps the pins over places in `root` stacked as the view moves. The scene
 * puts each where its place is; here they rise from there, or from the place
 * of the lowest in their stack.
 */
export const usePinStack = (
  root: () => HTMLElement | null,
  // The pins' ids, the most important first.
  order: () => string[],
) => {
  const { pause, resume } = useRafFn(
    () => {
      const elements = new Map(
        [
          ...(root()?.querySelectorAll<HTMLElement>("[data-starmap-pin]") ??
            []),
        ].map((element) => [element.dataset.starmapPin!, element]),
      );

      // All are measured before any is moved. A pin may have risen or be
      // hidden already, so its wrapper tells where it belongs.
      const pins = order().flatMap((key) => {
        const box = elements.get(key)?.parentElement?.getBoundingClientRect();
        return box
          ? [{ key, x: box.x + box.width / 2, y: box.y + box.height / 2 }]
          : [];
      });

      for (const { key, level, more, shift } of stackPins(pins)) {
        const element = elements.get(key)!;
        element.style.display = level ? "" : "none";
        element.style.setProperty("--starmap-pin-level", String(level));
        element.style.setProperty("--starmap-pin-x", `${shift.x}px`);
        element.style.setProperty("--starmap-pin-y", `${shift.y}px`);
        if (more) element.dataset.more = `+${more}`;
        else delete element.dataset.more;
      }
    },
    { immediate: false },
  );

  watch(
    () => order().length > 0,
    (any) => (any ? resume() : pause()),
    { immediate: true },
  );
};
