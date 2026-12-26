import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import type { Squad } from "@/services/fyApi";
import {
  STALE_AFTER_MS,
  conditionEvent,
  useSquadLive,
} from "@/frontend/composables/useSquadLive";

const kaori = { id: "u-kaori", username: "Kaori_Vance" };
const self = { id: "u-self", username: "mk_tracer" };

const squad = (overrides: Partial<Squad> = {}): Squad => ({
  code: "K7QX2M",
  createdById: self.id,
  createdAt: "2026-12-18T21:30:40Z",
  expiresAt: "2026-12-19T09:30:40Z",
  members: [
    { user: self, status: null, at: null },
    { user: kaori, status: null, at: null },
  ],
  ...overrides,
});

const statusMessage = (condition: "ok" | "downed" | "dead") => ({
  type: "status" as const,
  user: kaori,
  status: {
    condition,
    location: { id: "station", displayName: "People's Service Station Delta" },
  },
  at: new Date().toISOString(),
});

const setup = (initial: Squad | null = squad()) => {
  const source = ref<Squad | null>(initial);
  const onSelfLeft = vi.fn();
  const live = useSquadLive(source, { onSelfLeft, selfId: () => self.id });

  return { source, onSelfLeft, ...live };
};

beforeEach(() => {
  vi.useFakeTimers();
  vi.setSystemTime(new Date("2026-12-18T21:38:00Z"));
});

afterEach(() => {
  vi.useRealTimers();
});

describe("conditionEvent", () => {
  it("names the transitions the feed reports", () => {
    expect(conditionEvent("ok", "downed")).toBe("downed");
    expect(conditionEvent("downed", "dead")).toBe("died");
    expect(conditionEvent("downed", "ok")).toBe("revived");
    expect(conditionEvent("dead", "ok")).toBe("respawned");
    expect(conditionEvent(undefined, "ok")).toBeUndefined();
    expect(conditionEvent("ok", "ok")).toBeUndefined();
  });
});

describe("useSquadLive", () => {
  it("starts the feed with who created the squad", () => {
    const { members, events } = setup();

    expect(members.value.map(({ user }) => user.id)).toEqual([
      self.id,
      kaori.id,
    ]);
    expect(events.value.map(({ kind, username }) => [kind, username])).toEqual([
      ["created", "mk_tracer"],
    ]);
  });

  it("reports a member going down with where", () => {
    const { receive, members, events } = setup();

    receive(statusMessage("ok"));
    receive(statusMessage("downed"));

    expect(members.value[1].status?.condition).toBe("downed");
    expect(events.value[0]).toMatchObject({
      kind: "downed",
      username: "Kaori_Vance",
      location: "People's Service Station Delta",
    });
  });

  it("reports a ship coming under fire once until it stops", () => {
    const { receive, events } = setup();
    const send = (underFire: boolean | null) =>
      receive({
        ...statusMessage("ok"),
        status: {
          condition: "ok",
          ship: { className: "ANVL_Carrack", underFire },
        },
      });
    const reported = () =>
      events.value.filter(({ kind }) => kind === "underFire");

    send(false);
    expect(reported()).toHaveLength(0);

    send(true);
    send(true);
    expect(reported()).toHaveLength(1);
    expect(reported()[0]).toMatchObject({
      username: "Kaori_Vance",
      ship: "ANVL_Carrack",
    });

    send(null);
    send(true);
    expect(reported()).toHaveLength(2);
  });

  it("reports under fire again for a member back from no signal", () => {
    const { receive, tick, events } = setup();
    const underFire = {
      ...statusMessage("ok"),
      status: {
        condition: "ok" as const,
        ship: { className: "ANVL_Carrack", underFire: true },
      },
    };

    receive(underFire);
    vi.advanceTimersByTime(STALE_AFTER_MS + 1_000);
    tick();
    receive(underFire);

    expect(
      events.value.filter(({ kind }) => kind === "underFire"),
    ).toHaveLength(2);
  });

  it("adds members who join and drops those who leave", () => {
    const { receive, members, events } = setup();
    const brennan = { id: "u-brennan", username: "Brennan_Hale" };

    receive({ type: "joined", user: brennan });
    expect(members.value.map(({ user }) => user.id)).toContain(brennan.id);

    receive({ type: "left", user: brennan });
    expect(members.value.map(({ user }) => user.id)).not.toContain(brennan.id);
    expect(events.value.slice(0, 2).map(({ kind }) => kind)).toEqual([
      "left",
      "joined",
    ]);
  });

  it("tells the page when its own user left from elsewhere", () => {
    const { receive, onSelfLeft } = setup();

    receive({ type: "left", user: self });

    expect(onSelfLeft).toHaveBeenCalledOnce();
  });

  it("reports a member who stopped sending once", () => {
    const { receive, tick, events } = setup();

    receive(statusMessage("ok"));
    vi.advanceTimersByTime(STALE_AFTER_MS + 1_000);
    tick();
    tick();

    expect(events.value.filter(({ kind }) => kind === "stopped")).toHaveLength(
      1,
    );
  });

  it("measures staleness by when a status arrived, not the server's clock", () => {
    const { receive, tick, events, members } = setup();

    receive({ ...statusMessage("ok"), at: "2026-12-18T21:37:30Z" });
    tick();

    expect(members.value[1].at?.toISOString()).toBe("2026-12-18T21:38:00.000Z");
    expect(events.value.some(({ kind }) => kind === "stopped")).toBe(false);
  });

  it("keeps a quiet member's last status across a refetch of the same squad", async () => {
    const { receive, source, members } = setup();

    receive(statusMessage("downed"));
    source.value = squad();
    await nextTick();

    expect(members.value[1].status?.condition).toBe("downed");
  });

  it("starts over for another squad", async () => {
    const { receive, source, events } = setup();

    receive(statusMessage("downed"));
    source.value = squad({ code: "ABCDEF", createdAt: null });
    await nextTick();

    expect(events.value).toEqual([]);
  });
});
