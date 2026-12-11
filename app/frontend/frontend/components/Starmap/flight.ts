// How long one jump takes to fly, in seconds, and the longest a whole route
// may: a route of many jumps flies each of them faster.
const LEG_SECONDS = 2;
const ROUTE_SECONDS = 14;

// The shares of a jump spent spooling up and jumping; the rest is arriving.
const SPOOL_SHARE = 0.35;
const JUMP_SHARE = 0.5;

// How long the finished route stays lit before it goes back to its pulses.
const HOLD_SECONDS = 1.5;

export interface FlightFrame {
  // The jump being flown, or one past the last once the route is flown.
  leg: number;
  // How far along that jump, from 0 to 1.
  along: number;
  // How far the drive has spooled up, 0 while it is not spooling.
  spool: number;
  // How strongly the jump streaks, 0 before and after it.
  streak: number;
}

const easeInOut = (value: number) =>
  value < 0.5 ? 16 * value ** 5 : 1 - (2 - 2 * value) ** 5 / 2;

const legSeconds = (legs: number) =>
  Math.min(LEG_SECONDS, ROUTE_SECONDS / legs);

/**
 * Where a flight along a route's jumps is after so many seconds. Null once it
 * is over.
 */
export const flightAt = (seconds: number, legs: number): FlightFrame | null => {
  if (legs < 1 || seconds < 0) return null;

  const progress = seconds / legSeconds(legs);

  if (progress >= legs) {
    return seconds < legs * legSeconds(legs) + HOLD_SECONDS
      ? { leg: legs, along: 0, spool: 0, streak: 0 }
      : null;
  }

  const leg = Math.floor(progress);
  const share = progress - leg;
  const jump = Math.min(1, Math.max(0, (share - SPOOL_SHARE) / JUMP_SHARE));

  return {
    leg,
    along: easeInOut(jump),
    spool: share < SPOOL_SHARE ? share / SPOOL_SHARE : 0,
    streak: Math.sin(jump * Math.PI),
  };
};

/**
 * Where a pulse running along a jump is, from 0 to 1, as one of several
 * spread evenly over it.
 */
export const pulseAt = (seconds: number, index: number, count: number) =>
  (seconds / 3.2 + index / count) % 1;
