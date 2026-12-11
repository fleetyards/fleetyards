import { SCU_UNIT } from "@/shared/utils/CargoContainers";

type Room = { x: number; y: number; z: number };

type Measured = {
  capacityScu?: number | null;
  dimensions?: Room | null;
};

type Measure = string | number | null | undefined;

export type CapacityValues = {
  capacityScu: Measure;
  dimensionX: Measure;
  dimensionY: Measure;
  dimensionZ: Measure;
};

export const capacityValues = (inventory?: Measured): CapacityValues => ({
  capacityScu: inventory?.capacityScu ?? null,
  dimensionX: inventory?.dimensions?.x ?? null,
  dimensionY: inventory?.dimensions?.y ?? null,
  dimensionZ: inventory?.dimensions?.z ?? null,
});

const measure = (value: Measure) => {
  if (value === null || value === undefined || value === "") return null;

  const number = Number(value);

  return Number.isFinite(number) ? number : null;
};

// Whole SCU cells along a side. A hair of slack, as 8.75 / 1.25 in floats can
// come to a shade under 7.
const cellsAlong = (metres: number) => Math.floor(metres / SCU_UNIT + 1e-9);

/**
 * How much a room of the measures in the form holds: the capacity, once all
 * three are given. Undefined until then.
 */
export const roomCapacity = (values: CapacityValues) => {
  const sides = [values.dimensionX, values.dimensionY, values.dimensionZ].map(
    measure,
  );
  if (sides.some((side) => side === null)) return undefined;

  return (sides as number[]).reduce(
    (cells, side) => cells * cellsAlong(side),
    1,
  );
};

// Whether any of the room's measures has been filled in, which hands the
// capacity over to the room.
export const roomGiven = (values: CapacityValues) =>
  [values.dimensionX, values.dimensionY, values.dimensionZ].some(
    (side) => measure(side) !== null,
  );

/**
 * What the form says, as the API takes it. Null rather than left out, so a
 * cleared field clears what was stored. A room is all three measures or none:
 * `incomplete` names the ones still missing when only some are filled in. With
 * a room, the capacity is what fits in it, which the API works out itself.
 */
export const capacityPayload = (values: CapacityValues) => {
  const room = {
    dimensionX: measure(values.dimensionX),
    dimensionY: measure(values.dimensionY),
    dimensionZ: measure(values.dimensionZ),
  };
  const given = Object.values(room).filter((value) => value !== null);
  const incomplete =
    given.length && given.length < 3
      ? (Object.keys(room) as (keyof typeof room)[]).filter(
          (name) => room[name] === null,
        )
      : [];

  return {
    incomplete,
    data: {
      capacityScu: given.length ? null : measure(values.capacityScu),
      dimensions:
        given.length === 3
          ? {
              x: room.dimensionX as number,
              y: room.dimensionY as number,
              z: room.dimensionZ as number,
            }
          : null,
    },
  };
};
