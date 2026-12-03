import type { Icon } from "@/shared/components/DuotoneGlyph/glyph";
import { SHIP_GLYPH } from "@/shared/glyphs/ships";
import {
  NotificationRecordTypeEnum,
  type Notification,
  type NotificationTypeEnum,
} from "@/services/fyApi";

export type NotificationLink = {
  key: string;
  icon: Icon;
  to?: string;
  href?: string;
  primary?: boolean;
};

/*
 * What a notification's link actually leads to. Every type used to wear the
 * same "Open", so a fleet invite and a ship added to the hangar were told apart
 * only by the title above the button.
 *
 * Typed against the full enum on purpose: a new notification type then fails
 * the build here rather than quietly falling back to "Open" in production.
 */
const PRIMARY_ACTIONS: Record<`${NotificationTypeEnum}`, string> = {
  model_on_sale: "openModel",
  new_model: "openModel",
  hangar_sync_finished: "openHangar",
  hangar_sync_failed: "openHangar",
  fleet_invite: "openInvite",
  fleet_member_requested: "reviewRequest",
  fleet_member_accepted: "openMembers",
  fleet_request_accepted: "openFleet",
  fleet_joined_by_discord_role: "openFleet",
  fleet_inventory_item_added: "openInventory",
  fleet_event_published: "openEvent",
  fleet_event_locked: "openEvent",
  fleet_event_starting_soon: "openEvent",
  fleet_event_started: "openEvent",
  fleet_event_completed: "openEvent",
  fleet_event_cancelled: "openEvent",
  fleet_event_signup_added: "openRoster",
  fleet_event_signup_withdrawn: "openRoster",
  fleet_event_signup_confirmed: "openEvent",
  fleet_event_signup_assigned: "openEvent",
  fleet_event_signup_invited: "openEvent",
  inventory_transfer_received: "openTransfers",
  inventory_transfer_resolved: "openTransfers",
  fleet_event_signup_kicked: "openEvent",
  // A request received leads to the list it is answered on, so the button says
  // what is there rather than where it lives. An acceptance is news about a
  // relationship that exists, and that is the friends list itself.
  friend_request_received: "reviewRequest",
  friend_request_accepted: "openFriends",
  fleet_ally_request_received: "reviewRequest",
  fleet_ally_request_accepted: "openAllies",
  // Both lead to the tour: it is where the ask is answered, and where being on
  // it starts to mean something.
  tour_join_request_received: "reviewRequest",
  tour_join_request_accepted: "openTour",
  // The request leads to the squadron's requests tab, where it is answered.
  fleet_squadron_request_received: "reviewRequest",
  fleet_squadron_request_accepted: "openSquadron",
  // Answered on the member's own ship choice for that squadron.
  fleet_squadron_ship_request_received: "reviewRequest",
  fleet_squadron_ship_request_accepted: "openSquadron",
  fleet_task_force_ship_requested: "reviewRequest",
  fleet_task_force_ship_accepted: "openTaskForce",
  fleet_task_force_ship_fielded: "openEvent",
  fleet_contract_published: "openContract",
  fleet_contract_claimed: "openContract",
  fleet_contract_crew_requested: "openContract",
  fleet_contract_crew_answered: "openContract",
  fleet_contract_fulfilled: "openContract",
  fleet_contract_settled: "openPayouts",
  fleet_announcement_posted: "openFleet",
  payout_ledger_settled: "openPayouts",
  payout_entry_pending_review: "openPayouts",
  payout_entry_declined: "openPayouts",
  fleet_subscription_started: "openFleet",
  fleet_subscription_ended: "openFleet",
  fleet_rsi_verification_lost: "openFleet",
  fleet_fid_claim_opened: "openFleet",
  fleet_fid_claim_completed: "openFleet",
  fleet_fid_claim_cancelled: "openFleet",
  rsi_handle_verification_lost: "open",
  fleet_verification_requested: "open",
  raffle_won: "open",
  raffle_started: "open",
  raffle_last_day: "open",
  raffle_email_missing: "open",
  supporter_coverage_ending: "open",
  supporter_coverage_ended: "open",
  // The one type whose link an admin writes by hand, so there is nothing more
  // specific to promise than what the generic fallback already says.
  announcement: "open",
  feedback_reply: "openFeedback",
};

const ACTION_ICONS: Record<string, Icon> = {
  openHangar: "fa-duotone fa-warehouse",
  openModel: SHIP_GLYPH,
  openInvite: "fa-duotone fa-envelope-open",
  reviewRequest: "fa-duotone fa-user-check",
  openMembers: "fa-duotone fa-users",
  openFleet: "fa-duotone fa-shield",
  openInventory: "fa-duotone fa-boxes-stacked",
  openFriends: "fa-duotone fa-user-group",
  openAllies: "fa-duotone fa-handshake",
  openTransfers: "fa-duotone fa-right-left",
  openContract: "fa-duotone fa-clipboard-list",
  openEvent: "fa-duotone fa-calendar-day",
  openTour: "fa-duotone fa-coins",
  openSquadron: "fa-duotone fa-users",
  openTaskForce: "fa-duotone fa-flag-swallowtail",
  openPayouts: "fa-duotone fa-coins",
  openRoster: "fa-duotone fa-list-check",
  addToCalendar: "fa-duotone fa-calendar-plus",
  openFeedback: "fa-duotone fa-comment-lines",
  open: "fa-duotone fa-arrow-up-right-from-square",
};

// Where the shortcut to the fleet would either repeat the primary target or
// send the reader somewhere they cannot go yet - an invite is answered before
// its fleet is readable.
const NO_FLEET_SHORTCUT = ["openFleet", "openInvite"];

const icon = (key: string) => ACTION_ICONS[key] || ACTION_ICONS.open;

// The keys are camelCase because they are translation keys; the test ids the
// rest of the app hands out are kebab-case.
export const actionTestId = (key: string) =>
  `notification-action-${key.replace(/([a-z])([A-Z])/g, "$1-$2").toLowerCase()}`;

export const useNotificationActions = () => {
  const primaryLink = (
    notification: Notification,
  ): NotificationLink | undefined => {
    if (!notification.link) {
      return undefined;
    }

    const key = PRIMARY_ACTIONS[notification.notificationType] || "open";

    return { key, icon: icon(key), to: notification.link, primary: true };
  };

  /*
   * The side doors: the calendar file an event already serves, and the fleet
   * behind whatever the notification is about. Both come off the record
   * reference the payload carries, so neither costs a request.
   */
  const secondaryLinks = (notification: Notification): NotificationLink[] => {
    const record = notification.record;

    if (!record) {
      return [];
    }

    const links: NotificationLink[] = [];

    if (
      record.type === NotificationRecordTypeEnum.FLEET_EVENT &&
      record.fleetSlug &&
      record.eventSlug
    ) {
      links.push({
        key: "addToCalendar",
        icon: icon("addToCalendar"),
        href: `${window.API_ENDPOINT}/fleets/${record.fleetSlug}/events/${record.eventSlug}/event.ics`,
      });
    }

    const primaryKey = PRIMARY_ACTIONS[notification.notificationType];

    if (record.fleetSlug && !NO_FLEET_SHORTCUT.includes(primaryKey)) {
      links.push({
        key: "openFleet",
        icon: icon("openFleet"),
        to: `/fleets/${record.fleetSlug}`,
      });
    }

    return links;
  };

  const linksFor = (notification: Notification): NotificationLink[] => {
    const primary = primaryLink(notification);

    return [...(primary ? [primary] : []), ...secondaryLinks(notification)];
  };

  return { primaryLink, secondaryLinks, linksFor };
};
