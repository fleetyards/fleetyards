// Where the reel stops. The winner sits there, with names past it so the last
// one in line is never given away.
export const STOP = 48;
const PAST_STOP = 4;

export const SPIN_MS = 5200;

const shuffled = (names: string[], random: () => number) => {
  const result = [...names];
  for (let index = result.length - 1; index > 0; index -= 1) {
    const other = Math.floor(random() * (index + 1));
    [result[index], result[other]] = [result[other], result[index]];
  }
  return result;
};

/**
 * The names a draw spins through: the entrants in a random order, over again
 * where they are few, with the winner only where the reel stops.
 */
export const buildReel = (
  entrants: string[],
  winner: string,
  random: () => number = Math.random,
) => {
  const others = shuffled(
    [...new Set(entrants)].filter((name) => name !== winner),
    random,
  );
  if (!others.length) return [];

  return Array.from({ length: STOP + PAST_STOP + 1 }, (_, index) =>
    index === STOP ? winner : others[index % others.length],
  );
};

/**
 * How far the reel has run after so many milliseconds, slowing to its stop.
 */
export const reelAt = (ms: number) => {
  const share = Math.min(1, Math.max(0, ms / SPIN_MS));

  return STOP * (1 - (1 - share) ** 4.2);
};
