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

/**
 * What the form says, as the API takes it. Null rather than left out, so a
 * cleared field clears what was stored. A room is all three measures or none:
 * `incomplete` names the ones still missing when only some are filled in.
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
      capacityScu: measure(values.capacityScu),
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
