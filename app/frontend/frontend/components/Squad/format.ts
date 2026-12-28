import type { SquadMemberStatus } from "@/services/fyApi";
import {
  isStale,
  type SquadMemberLive,
} from "@/frontend/composables/useSquadLive";

export type SquadMemberState =
  | "ok"
  | "downed"
  | "dead"
  | "unknown"
  | "noSignal";

type Gauge = { current: number; max: number } | null | undefined;

export const gaugePercent = (gauge: Gauge) =>
  gauge && gauge.max > 0
    ? Math.round((gauge.current / gauge.max) * 100)
    : undefined;

export const fractionPercent = (value: number | null | undefined) =>
  value === null || value === undefined ? undefined : Math.round(value * 100);

// The game's class names lead with the manufacturer's code, ANVL_Carrack or
// DRAK_Cutlass_Black, which the model name leaves out.
export const shipLabel = (className: string) => {
  const parts = className.split("_");

  return parts.length > 1 ? parts.slice(1).join(" ") : className;
};

export const memberState = (
  member: SquadMemberLive,
  now: number,
): SquadMemberState => {
  if (!member.status || isStale(member, now)) return "noSignal";

  return member.status.condition;
};

export const needsHelp = (state: SquadMemberState) =>
  state === "downed" || state === "dead";

const minutes = (seconds: number) =>
  `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, "0")}`;

// m:ss, for how long somebody has been down.
export const clock = (since: string | null | undefined, now: number) => {
  if (!since) return undefined;

  const seconds = Math.max(
    0,
    Math.floor((now - new Date(since).getTime()) / 1_000),
  );

  return minutes(seconds);
};

// m:ss until a jump ends. The time left was right when the status arrived.
export const countdown = (
  etaSeconds: number | null | undefined,
  at: Date | null,
  now: number,
) => {
  if (etaSeconds === null || etaSeconds === undefined || !at) return undefined;

  const seconds = Math.max(
    0,
    Math.ceil((at.getTime() - now) / 1_000 + etaSeconds),
  );

  return minutes(seconds);
};

export const secondsAgo = (at: Date | null, now: number) =>
  at ? Math.max(0, Math.floor((now - at.getTime()) / 1_000)) : undefined;

// System › planet › place. Overlays before the path send only the place.
export const locationPath = (location: SquadMemberStatus["location"]) => {
  if (!location) return undefined;

  const steps = location.hierarchy?.length ? location.hierarchy : [location];
  const names = steps.map((step) => step.displayName).filter(Boolean);

  return names.length ? names.join(" › ") : undefined;
};

// The path starts at the system. A lone place says nothing about its own.
export const locationSystem = (location: SquadMemberStatus["location"]) =>
  location?.hierarchy?.[0]?.displayName || undefined;

// Whether a member plays on the same game server as the viewer: undefined
// while either server is unknown.
export const sameServer = (
  status: SquadMemberStatus | null | undefined,
  ownShard: string | null | undefined,
) => (ownShard && status?.shard ? status.shard === ownShard : undefined);

export const healthOf = (status: SquadMemberStatus | null) =>
  gaugePercent(status?.health);
