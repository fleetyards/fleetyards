import type { BeaconPosition } from "@/services/fyApi";

type Vector = [number, number, number];

export const MARKER_SYSTEMS = ["stanton", "pyro", "nyx"] as const;
export type MarkerSystem = (typeof MARKER_SYSTEMS)[number];

// Up to this height over a planet or moon, a position turns with it.
const GROUND = 100_000;

// The planets and moons there is ground to stand on, by the names the game uses:
// system, centre and radius in metres in the system's frame, from the game files
// (5.0.205). The overlay has the same table and ignores a marker whose body does
// not match its coordinates, so the two have to agree.
// prettier-ignore
const BODIES: [id: string, system: MarkerSystem, center: Vector, radius: number][] = [
  ["Stanton1", "stanton", [12850457093, 0, 0], 1000000],
  ["Stanton1a", "stanton", [12892673308.861, -31476128.84, 0], 344500],
  ["Stanton1b", "stanton", [12905757636.431, 40955550.56, 0], 274000],
  ["Stanton1c", "stanton", [12792686359.418, -74464580.982, 0], 340833],
  ["Stanton1d", "stanton", [12830194715.813, 114913608.6, 0], 325000],
  ["Stanton2", "stanton", [-18962176000, -2664960000, 0], 7450000],
  ["Stanton2a", "stanton", [-18987611119.233, -2709009660.705, 0], 260333],
  ["Stanton2b", "stanton", [-18930539539.535, -2610158765.499, 0], 295167],
  ["Stanton2c", "stanton", [-19022916798.927, -2613996151.998, 0], 313000],
  ["Stanton3", "stanton", [18587664739.856, -22151916920.313, 0], 800000],
  ["Stanton3a", "stanton", [18703607171.556, -22121650133.864, 0], 223000],
  ["Stanton3b", "stanton", [18379649309.867, -22000466768.038, 0], 283833.3],
  ["Stanton4", "stanton", [22462085252.485, 37185744964.83, 0], 1000000],
  ["Stanton4a", "stanton", [22398369308.247, 37168840679.011, 0], 240333],
  ["Stanton4b", "stanton", [22476728220.51, 37091020074.376, 0], 337167],
  ["Stanton4c", "stanton", [22488109735.701, 37081123564.679, 0], 212833],
  ["Pyro1", "pyro", [-7920920786.491, -2386976562.767, 0], 411700],
  ["Pyro2", "pyro", [6057267247.224, -8724931001.031, 0], 529500],
  ["Pyro3", "pyro", [-16103894597.734, 7587938564.801, 0], 413900],
  ["Pyro4", "pyro", [-3704136995.582, -43071659154.45, 0], 321400],
  ["Pyro5", "pyro", [-3912426189.469, -42758732445.237, 0], 7812300],
  ["Pyro5a", "pyro", [-3965334859.064, -42774798593.104, 0], 393170],
  ["Pyro5b", "pyro", [-3889836650.227, -42688068259.698, 0], 365810],
  ["Pyro5c", "pyro", [-3815640767.06, -42729093410.55, 0], 431000],
  ["Pyro5d", "pyro", [-3946434500.12, -42879838567.699, 0], 392240],
  ["Pyro5e", "pyro", [-3780111824.685, -42827195910.57, 0], 465670],
  ["Pyro5f", "pyro", [-4049991719.021, -42648947152.08, 0], 452830],
  ["Pyro6", "pyro", [-48118274316.303, 48503130950.337, 0], 285000],
  ["Nyx1", "nyx", [6469339219.763, -3794425469.167, 0], 1000000],
];

/** The numbers in what the game's /showlocation copies: "Coordinates: x:1 y:2 z:3". */
export const parseCoordinates = (text: string): Vector | null => {
  const found = ["x", "y", "z"].map((axis) => {
    const value = new RegExp(
      `\\b${axis}:\\s*([-+]?\\d+(?:\\.\\d+)?(?:e[-+]?\\d+)?)`,
      "i",
    ).exec(text)?.[1];
    return value === undefined ? NaN : Number(value);
  });

  return found.every((value) => Math.abs(value) < 1e12)
    ? (found as Vector)
    : null;
};

/** The planet or moon whose ground is near, in whichever system it is. */
const bodyAt = (pos: Vector) =>
  BODIES.find(([, , center, radius]) => {
    const height = Math.hypot(...pos.map((v, i) => v - center[i])) - radius;
    // Nobody is far below the ground.
    return height >= -0.1 * radius && height < GROUND;
  });

/** The system the coordinates can only be in, or null in open space. */
export const systemAt = (pos: Vector) => bodyAt(pos)?.[1] ?? null;

/**
 * Where a marker stands. Planets turn, so the coordinates are taken to be the
 * ones of this moment.
 */
export const positionAt = (
  pos: Vector,
  system: MarkerSystem,
): BeaconPosition => {
  const body = bodyAt(pos);

  return {
    system: body?.[1] ?? system,
    body: body?.[0] ?? null,
    pos,
    at: new Date().toISOString(),
    gameTime: null,
  };
};
