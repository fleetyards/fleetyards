import { describe, expect, it, beforeEach } from "vitest";
import { createPinia, setActivePinia } from "pinia";
import type { User } from "@/services/fyApi";
import { usePresence } from "@/shared/composables/usePresence";
import { useSessionStore } from "@/frontend/stores/session";
import { useMemberPresence } from "./useMemberPresence";

const USER = "11111111-1111-1111-1111-111111111111";

const READER = "22222222-2222-2222-2222-222222222222";

beforeEach(() => {
  setActivePinia(createPinia());
  usePresence().resetPresence();
});

const signIn = (user: Partial<User>) => {
  useSessionStore().currentUser = { id: READER, ...user } as User;
};

describe("useMemberPresence", () => {
  it("draws no dot for a row the API declined to answer for", () => {
    expect(useMemberPresence().onlineFor({ userId: USER })).toBeUndefined();
  });

  it("reads the payload until a transition arrives", () => {
    const { onlineFor } = useMemberPresence();

    expect(onlineFor({ userId: USER, online: true })).toBe(true);

    usePresence().applyPresence({ userId: USER, online: false });

    expect(onlineFor({ userId: USER, online: true })).toBe(false);
  });

  it("reads the reader online whatever the payload or the cable said", () => {
    signIn({ showOnlineStatus: false });
    const { onlineFor } = useMemberPresence();

    usePresence().applyPresence({ userId: READER, online: false });

    expect(onlineFor({ userId: READER, online: false })).toBe(true);
    expect(onlineFor({ userId: READER })).toBeUndefined();
  });

  it("says the reader's status is hidden only for the reader", () => {
    signIn({ showOnlineStatus: false });
    const { hiddenFor, isSelf } = useMemberPresence();

    expect(isSelf(READER)).toBe(true);
    expect(hiddenFor(READER)).toBe(true);
    expect(hiddenFor(USER)).toBe(false);

    signIn({ showOnlineStatus: true });

    expect(hiddenFor(READER)).toBe(false);
  });

  it("matches the reader by username where a payload has no id", () => {
    signIn({ username: "mortimer", showOnlineStatus: false });
    const { hiddenForUsername } = useMemberPresence();

    expect(hiddenForUsername("mortimer")).toBe(true);
    expect(hiddenForUsername("zulu")).toBe(false);
    expect(hiddenForUsername(undefined)).toBe(false);
  });

  it("takes the timestamp a transition carried", () => {
    const { lastActiveAtFor } = useMemberPresence();

    usePresence().applyPresence({
      userId: USER,
      online: false,
      lastActiveAt: "2026-09-20T12:00:00Z",
    });

    expect(
      lastActiveAtFor({ userId: USER, lastActiveAt: "2026-09-20T10:00:00Z" }),
    ).toBe("2026-09-20T12:00:00Z");
  });
});
