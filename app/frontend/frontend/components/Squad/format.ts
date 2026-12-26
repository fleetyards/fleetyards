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

// m:ss, for how long somebody has been down.
export const clock = (since: string | null | undefined, now: number) => {
  if (!since) return undefined;

  const seconds = Math.max(
    0,
    Math.floor((now - new Date(since).getTime()) / 1_000),
  );

  return `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, "0")}`;
};

export const secondsAgo = (at: Date | null, now: number) =>
  at ? Math.max(0, Math.floor((now - at.getTime()) / 1_000)) : undefined;

export const healthOf = (status: SquadMemberStatus | null) =>
  gaugePercent(status?.health);
