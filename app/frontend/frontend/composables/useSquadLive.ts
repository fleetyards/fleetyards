import { useIntervalFn } from "@vueuse/core";
import type {
  Squad,
  SquadMemberStatus,
  UserRefWithAvatar,
} from "@/services/fyApi";
import type { SquadStatusData } from "@/services/fyCable/channels/SquadStatusChannel";

// The overlay sends about once a second and the server forgets a status after
// fifteen, so a member quiet for longer than this has stopped sending.
export const STALE_AFTER_MS = 10_000;

const MAX_EVENTS = 50;

// The shared user ref leaves every field optional; the squad always sends an
// id and a username.
export type SquadUser = Required<Pick<UserRefWithAvatar, "id" | "username">> &
  Pick<UserRefWithAvatar, "avatar">;

const toUser = (user: UserRefWithAvatar): SquadUser => ({
  id: user.id ?? "",
  username: user.username ?? "",
  avatar: user.avatar,
});

export type SquadMemberLive = {
  user: SquadUser;
  status: SquadMemberStatus | null;
  // When the latest status arrived. It stays after the member goes quiet, so
  // the card can say how long ago that was.
  at: Date | null;
};

export type SquadEventKind =
  | "created"
  | "joined"
  | "left"
  | "downed"
  | "died"
  | "revived"
  | "respawned"
  | "underFire"
  | "stopped";

export type SquadEvent = {
  id: number;
  kind: SquadEventKind;
  at: Date;
  username: string;
  location?: string | null;
  // The game's class name.
  ship?: string;
};

type Condition = SquadMemberStatus["condition"];

export const conditionEvent = (
  previous: Condition | undefined,
  next: Condition,
): SquadEventKind | undefined => {
  if (previous === next) return undefined;
  if (next === "downed") return "downed";
  if (next === "dead") return "died";
  if (next === "ok" && previous === "downed") return "revived";
  if (next === "ok" && previous === "dead") return "respawned";

  return undefined;
};

export const isStale = (member: SquadMemberLive, now: number) =>
  !member.at || now - member.at.getTime() > STALE_AFTER_MS;

export const useSquadLive = (
  squad: Ref<Squad | null | undefined>,
  options: { onSelfLeft?: () => void; selfId: () => string | undefined },
) => {
  const members = ref<SquadMemberLive[]>([]);
  const events = ref<SquadEvent[]>([]);
  const now = ref(Date.now());

  let nextEventId = 0;
  let code: string | undefined;
  const stale = new Set<string>();

  const record = (event: Omit<SquadEvent, "id">) => {
    nextEventId += 1;
    events.value = [{ ...event, id: nextEventId }, ...events.value].slice(
      0,
      MAX_EVENTS,
    );
  };

  const find = (userId: string) =>
    members.value.find((member) => member.user.id === userId);

  /*
   * A new code starts over. The same code again, after a refetch, keeps what
   * the page already knew: the server forgets a quiet member's status, while
   * the page that saw it keeps the last one.
   */
  const seed = (value: Squad | null | undefined) => {
    if (!value) {
      code = undefined;
      members.value = [];
      events.value = [];
      stale.clear();
      return;
    }

    if (value.code !== code) {
      code = value.code;
      events.value = [];
      stale.clear();

      if (value.createdAt) {
        const creator = value.members.find(
          (member) => member.user.id === value.createdById,
        );

        if (creator) {
          record({
            kind: "created",
            at: new Date(value.createdAt),
            username: creator.user.username ?? "",
          });
        }
      }

      members.value = value.members.map((member) => ({
        user: toUser(member.user),
        status: member.status,
        at: member.at ? new Date(member.at) : null,
      }));
      return;
    }

    members.value = value.members.map((member) => {
      const known = find(member.user.id ?? "");
      const at = member.at ? new Date(member.at) : null;

      if (known?.at && (!at || known.at > at)) return known;

      return { user: toUser(member.user), status: member.status, at };
    });
  };

  watch(squad, seed, { immediate: true });

  const receive = (message: SquadStatusData) => {
    const at = new Date();
    const user = toUser(message.user);

    if (message.type === "status") {
      const known = find(user.id);
      const kind = conditionEvent(
        known?.status?.condition,
        message.status.condition,
      );

      if (kind) {
        record({
          kind,
          at,
          username: user.username,
          location: message.status.location?.displayName,
        });
      }

      const ship = message.status.ship;

      // What a member sent before going quiet says nothing about now.
      const wasUnderFire =
        !stale.has(user.id) && known?.status?.ship?.underFire === true;

      if (ship?.underFire && !wasUnderFire) {
        record({
          kind: "underFire",
          at,
          username: user.username,
          ship: ship.className,
        });
      }

      stale.delete(user.id);

      // Received rather than sent time: staleness is measured against this
      // browser's clock, which need not agree with the server's.
      const updated = { user, status: message.status, at };

      members.value = known
        ? members.value.map((member) =>
            member.user.id === user.id ? updated : member,
          )
        : [...members.value, updated];
      return;
    }

    if (message.type === "joined") {
      if (!find(user.id)) {
        members.value = [...members.value, { user, status: null, at: null }];
      }
      record({ kind: "joined", at, username: user.username });
      return;
    }

    members.value = members.value.filter(
      (member) => member.user.id !== user.id,
    );
    stale.delete(user.id);
    record({ kind: "left", at, username: user.username });

    if (user.id === options.selfId()) options.onSelfLeft?.();
  };

  // Only a member who was sending goes quiet; one who never sent since the
  // page opened has nothing to stop.
  const tick = () => {
    now.value = Date.now();

    members.value.forEach((member) => {
      if (!member.at || stale.has(member.user.id)) return;
      if (!isStale(member, now.value)) return;

      stale.add(member.user.id);
      record({
        kind: "stopped",
        at: new Date(now.value),
        username: member.user.username,
      });
    });
  };

  useIntervalFn(tick, 1_000);

  return { members, events, now, receive, tick };
};
