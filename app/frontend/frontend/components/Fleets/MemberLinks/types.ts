import type { RsiHandleVerifiedViaEnum } from "@/services/fyApi";
import type { MemberContact } from "@/frontend/components/base/MemberContactMenu/types";

// Structural so a friend's profile renders the same links as a fleet member.
export interface MemberProfileLinks extends MemberContact {
  homepage?: string;
  discord?: string;
  youtube?: string;
  twitch?: string;
  rsiHandleVerifiedVia?: RsiHandleVerifiedViaEnum;
}
