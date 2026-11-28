import { usePresence } from "@/shared/composables/usePresence";
import { useSessionStore } from "@/frontend/stores/session";

/** Anything a row knows about the person in it. */
export interface PresenceSubject {
  userId?: string | null;
  online?: boolean;
  lastActiveAt?: string | null;
}

/**
 * The dot as a surface should read it: the live map where it has an answer,
 * the payload the page arrived with otherwise, and nothing at all where the
 * reader is not entitled to one.
 */
export const useMemberPresence = () => {
  const { isOnline, lastActiveAt } = usePresence();

  const sessionStore = useSessionStore();

  const isSelf = (userId?: string | null) =>
    !!userId && userId === sessionStore.currentUser?.id;

  const hiddenFor = (userId?: string | null) =>
    isSelf(userId) && sessionStore.currentUser?.showOnlineStatus === false;

  // For payloads that name a user without their id: a search result, a public
  // profile.
  const hiddenForUsername = (username?: string | null) =>
    !!username &&
    username === sessionStore.currentUser?.username &&
    sessionStore.currentUser?.showOnlineStatus === false;

  /*
   * `undefined` means no dot. A row whose payload carried no `online` is one
   * the API declined to answer for — a fleet on the shared alliance view — and
   * drawing a grey dot there would assert something nobody said.
   */
  const onlineFor = (subject: PresenceSubject) => {
    if (subject.online === undefined) {
      return undefined;
    }

    // Whoever reads the page is on it, so their own dot is green even before
    // the cable has said so, and while they hide it from everybody else.
    if (isSelf(subject.userId)) {
      return true;
    }

    return isOnline(subject.userId, subject.online);
  };

  const lastActiveAtFor = (subject: PresenceSubject) =>
    lastActiveAt(subject.userId, subject.lastActiveAt);

  return {
    isSelf,
    hiddenFor,
    hiddenForUsername,
    onlineFor,
    lastActiveAtFor,
  };
};
