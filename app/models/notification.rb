# frozen_string_literal: true

class Notification < ApplicationRecord
  belongs_to :user
  belongs_to :record, polymorphic: true, optional: true

  enum :notification_type, {
    model_on_sale: "model_on_sale",
    new_model: "new_model",
    hangar_sync_finished: "hangar_sync_finished",
    hangar_sync_failed: "hangar_sync_failed",
    fleet_invite: "fleet_invite",
    fleet_member_requested: "fleet_member_requested",
    fleet_member_accepted: "fleet_member_accepted",
    fleet_request_accepted: "fleet_request_accepted",
    fleet_joined_by_discord_role: "fleet_joined_by_discord_role",
    fleet_inventory_item_added: "fleet_inventory_item_added",
    fleet_event_published: "fleet_event_published",
    fleet_event_locked: "fleet_event_locked",
    fleet_event_starting_soon: "fleet_event_starting_soon",
    fleet_event_started: "fleet_event_started",
    fleet_event_completed: "fleet_event_completed",
    fleet_event_cancelled: "fleet_event_cancelled",
    fleet_event_signup_added: "fleet_event_signup_added",
    fleet_event_signup_withdrawn: "fleet_event_signup_withdrawn",
    fleet_event_signup_confirmed: "fleet_event_signup_confirmed",
    fleet_event_signup_assigned: "fleet_event_signup_assigned",
    fleet_event_signup_invited: "fleet_event_signup_invited",
    fleet_event_signup_kicked: "fleet_event_signup_kicked",
    inventory_transfer_received: "inventory_transfer_received",
    inventory_transfer_resolved: "inventory_transfer_resolved",
    friend_request_received: "friend_request_received",
    friend_request_accepted: "friend_request_accepted",
    fleet_ally_request_received: "fleet_ally_request_received",
    fleet_ally_request_accepted: "fleet_ally_request_accepted",
    tour_join_request_received: "tour_join_request_received",
    tour_join_request_accepted: "tour_join_request_accepted",
    fleet_squadron_request_received: "fleet_squadron_request_received",
    fleet_squadron_request_accepted: "fleet_squadron_request_accepted",
    fleet_squadron_ship_request_received: "fleet_squadron_ship_request_received",
    fleet_squadron_ship_request_accepted: "fleet_squadron_ship_request_accepted",
    fleet_task_force_ship_requested: "fleet_task_force_ship_requested",
    fleet_task_force_ship_accepted: "fleet_task_force_ship_accepted",
    fleet_task_force_ship_fielded: "fleet_task_force_ship_fielded",
    fleet_contract_published: "fleet_contract_published",
    fleet_contract_claimed: "fleet_contract_claimed",
    fleet_contract_crew_requested: "fleet_contract_crew_requested",
    fleet_contract_crew_answered: "fleet_contract_crew_answered",
    fleet_contract_fulfilled: "fleet_contract_fulfilled",
    fleet_contract_settled: "fleet_contract_settled",
    fleet_announcement_posted: "fleet_announcement_posted",
    payout_ledger_settled: "payout_ledger_settled",
    payout_entry_pending_review: "payout_entry_pending_review",
    payout_entry_declined: "payout_entry_declined",
    fleet_subscription_started: "fleet_subscription_started",
    fleet_subscription_ended: "fleet_subscription_ended",
    fleet_rsi_verification_lost: "fleet_rsi_verification_lost",
    fleet_fid_claim_opened: "fleet_fid_claim_opened",
    fleet_fid_claim_completed: "fleet_fid_claim_completed",
    fleet_fid_claim_cancelled: "fleet_fid_claim_cancelled",
    rsi_handle_verification_lost: "rsi_handle_verification_lost",
    fleet_verification_requested: "fleet_verification_requested",
    raffle_won: "raffle_won",
    raffle_started: "raffle_started",
    raffle_last_day: "raffle_last_day",
    raffle_email_missing: "raffle_email_missing",
    supporter_coverage_ending: "supporter_coverage_ending",
    supporter_coverage_ended: "supporter_coverage_ended",
    announcement: "announcement",
    feedback_reply: "feedback_reply"
  }

  TYPES = {
    model_on_sale: {
      retention: 30.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { VehicleMailer.on_sale(notification.record).deliver_later },
      preference_defaults: {app: false, mail: false, push: false, discord: false}
    },
    new_model: {
      retention: 30.days,
      channels: %i[app mail],
      mailer: ->(notification) { ModelMailer.notify_new(notification.user.email, notification.record).deliver_later }
    },
    hangar_sync_finished: {
      retention: 90.days,
      channels: %i[app push discord]
    },
    hangar_sync_failed: {
      retention: 90.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { NotificationMailer.notification(notification).deliver_later }
    },
    fleet_invite: {
      retention: 30.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) {
        membership = notification.record
        FleetMembershipMailer.new_invite(notification.user.email, notification.user.username, membership.fleet).deliver_later
      },
      preference_defaults: {app: true, mail: true, push: false}
    },
    fleet_member_requested: {
      retention: 30.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) {
        membership = notification.record
        FleetMembershipMailer.member_requested(notification.user.email, membership.user.username, membership.fleet).deliver_later
      },
      preference_defaults: {app: true, mail: true, push: false}
    },
    fleet_member_accepted: {
      retention: 30.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) {
        membership = notification.record
        FleetMembershipMailer.member_accepted(notification.user.email, membership.user.username, membership.fleet).deliver_later
      },
      preference_defaults: {app: true, mail: true, push: false}
    },
    fleet_request_accepted: {
      retention: 30.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) {
        membership = notification.record
        FleetMembershipMailer.fleet_accepted(notification.user.email, notification.user.username, membership.fleet).deliver_later
      },
      preference_defaults: {app: true, mail: true, push: false}
    },
    fleet_joined_by_discord_role: {
      retention: 30.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) {
        membership = notification.record
        FleetMembershipMailer.joined_by_discord_role(notification.user.email, notification.user.username, membership.fleet).deliver_later
      },
      preference_defaults: {app: true, mail: true, push: false}
    },
    fleet_inventory_item_added: {
      retention: 14.days,
      channels: %i[app],
      preference_defaults: {app: true, mail: false, push: false}
    },
    fleet_event_published: {
      retention: 30.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { FleetEventMailer.published(notification).deliver_later },
      preference_defaults: {app: true, mail: false, push: false}
    },
    fleet_event_locked: {
      retention: 14.days,
      channels: %i[app mail],
      mailer: ->(notification) { FleetEventMailer.locked(notification).deliver_later },
      preference_defaults: {app: true, mail: false, push: false}
    },
    fleet_event_starting_soon: {
      retention: 7.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { FleetEventMailer.starting_soon(notification).deliver_later },
      preference_defaults: {app: true, mail: true, push: false}
    },
    fleet_event_started: {
      retention: 7.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { FleetEventMailer.started(notification).deliver_later },
      preference_defaults: {app: true, mail: false, push: false}
    },
    fleet_event_completed: {
      retention: 14.days,
      channels: %i[app mail],
      mailer: ->(notification) { FleetEventMailer.completed(notification).deliver_later },
      preference_defaults: {app: false, mail: false, push: false}
    },
    fleet_event_cancelled: {
      retention: 30.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { FleetEventMailer.cancelled(notification).deliver_later },
      preference_defaults: {app: true, mail: true, push: false}
    },
    fleet_event_signup_added: {
      retention: 14.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { FleetEventMailer.signup_added(notification).deliver_later },
      preference_defaults: {app: true, mail: false, push: false}
    },
    fleet_event_signup_withdrawn: {
      retention: 14.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { FleetEventMailer.signup_withdrawn(notification).deliver_later },
      preference_defaults: {app: true, mail: false, push: false}
    },
    fleet_event_signup_confirmed: {
      retention: 14.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { FleetEventMailer.signup_confirmed(notification).deliver_later },
      preference_defaults: {app: true, mail: false, push: false}
    },
    fleet_event_signup_assigned: {
      retention: 14.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { FleetEventMailer.signup_assigned(notification).deliver_later },
      preference_defaults: {app: true, mail: false, push: false}
    },
    fleet_event_signup_invited: {
      retention: 14.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { FleetEventMailer.signup_invited(notification).deliver_later },
      preference_defaults: {app: true, mail: false, push: false}
    },
    fleet_event_signup_kicked: {
      retention: 14.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { FleetEventMailer.signup_kicked(notification).deliver_later },
      preference_defaults: {app: true, mail: false, push: false}
    },
    # Two types rather than one per terminal state: who is told and what they
    # are told differ, but the outcome is a word in the body, not a different
    # kind of event.
    inventory_transfer_received: {
      retention: 30.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { NotificationMailer.notification(notification).deliver_later }
    },
    inventory_transfer_resolved: {
      retention: 30.days,
      channels: %i[app]
    },
    # Two types per relationship, not four. There is deliberately no
    # notification for a decline and obviously none for an ignore -- an ignore
    # that pings the sender is not an ignore, and a decline that does makes
    # declining the more hostile of the two answers. The same shape the
    # membership types already take, which have never had a declined
    # counterpart either.
    friend_request_received: {
      retention: 30.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { NotificationMailer.notification(notification).deliver_later },
      preference_defaults: {app: true, mail: false, push: false}
    },
    friend_request_accepted: {
      retention: 30.days,
      channels: %i[app push discord],
      preference_defaults: {app: true, mail: false, push: false}
    },
    fleet_ally_request_received: {
      retention: 30.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { NotificationMailer.notification(notification).deliver_later },
      preference_defaults: {app: true, mail: false, push: false}
    },
    fleet_ally_request_accepted: {
      retention: 30.days,
      channels: %i[app push discord],
      preference_defaults: {app: true, mail: false, push: false}
    },
    # Asking onto a tour and being let on, and nothing in between: a decline is
    # the organiser's answer to give in their own words, not a notification
    # telling somebody they were turned down.
    tour_join_request_received: {
      retention: 30.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { NotificationMailer.notification(notification).deliver_later },
      preference_defaults: {app: true, mail: false, push: false}
    },
    tour_join_request_accepted: {
      retention: 30.days,
      channels: %i[app push discord],
      preference_defaults: {app: true, mail: false, push: false}
    },
    fleet_squadron_request_received: {
      retention: 30.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { NotificationMailer.notification(notification).deliver_later },
      preference_defaults: {app: true, mail: false, push: false}
    },
    fleet_squadron_request_accepted: {
      retention: 30.days,
      channels: %i[app push discord],
      preference_defaults: {app: true, mail: false, push: false}
    },
    fleet_squadron_ship_request_received: {
      retention: 30.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { NotificationMailer.notification(notification).deliver_later },
      preference_defaults: {app: true, mail: false, push: false}
    },
    fleet_squadron_ship_request_accepted: {
      retention: 30.days,
      channels: %i[app push discord],
      preference_defaults: {app: true, mail: false, push: false}
    },
    fleet_task_force_ship_requested: {
      retention: 30.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { NotificationMailer.notification(notification).deliver_later },
      preference_defaults: {app: true, mail: false, push: false}
    },
    fleet_task_force_ship_accepted: {
      retention: 30.days,
      channels: %i[app push discord],
      preference_defaults: {app: true, mail: false, push: false}
    },
    fleet_task_force_ship_fielded: {
      retention: 30.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { NotificationMailer.notification(notification).deliver_later },
      preference_defaults: {app: true, mail: false, push: false}
    },
    # A new job on the board goes to every member who can see it, so it is off
    # by default on mail -- the app badge is enough for something nobody has to
    # answer.
    fleet_contract_published: {
      retention: 30.days,
      channels: %i[app push discord],
      preference_defaults: {app: true, mail: false, push: false}
    },
    fleet_contract_claimed: {
      retention: 30.days,
      channels: %i[app push discord]
    },
    fleet_contract_crew_requested: {
      retention: 30.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { NotificationMailer.notification(notification).deliver_later }
    },
    fleet_contract_crew_answered: {
      retention: 30.days,
      channels: %i[app push discord]
    },
    fleet_contract_fulfilled: {
      retention: 90.days,
      channels: %i[app]
    },
    # The payout list is final from here, and it is what people pay against, so
    # it is kept as long as a fulfilment is.
    fleet_contract_settled: {
      retention: 90.days,
      channels: %i[app]
    },
    # What officers want the whole fleet to read. It reaches every member, so
    # mail, push and Discord wait for the member to ask for them -- the app
    # badge and the dashboard already carry it.
    fleet_announcement_posted: {
      retention: 30.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { NotificationMailer.notification(notification).deliver_later },
      preference_defaults: {app: true, mail: false, push: false, discord: false}
    },
    payout_ledger_settled: {
      retention: 90.days,
      channels: %i[app]
    },
    # Short-lived on purpose: once the expense is answered the notification
    # has done its job, and the ledger itself shows the outcome.
    payout_entry_pending_review: {
      retention: 30.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { NotificationMailer.notification(notification).deliver_later }
    },
    payout_entry_declined: {
      retention: 30.days,
      channels: %i[app push discord]
    },
    # Kept a year rather than 90 days, and both are app-only.
    #
    # A fleet losing four capabilities is the kind of thing somebody asks about
    # months later -- "when did we lose contracts, and why" -- and the answer
    # should still be in the inbox when they do. Mail is not offered because it
    # would arrive at every admin of every fleet whose payer changed their mind,
    # and Discord because a fleet's entitlement is not channel business.
    # On by default and stated rather than inherited: the whole point is
    # that a fleet is told before it meets a 403, and a default that could drift
    # with CHANNEL_DEFAULTS is not something to leave implicit here.
    fleet_subscription_started: {
      retention: 365.days,
      channels: %i[app],
      preference_defaults: {app: true, mail: false, push: false, discord: false}
    },
    fleet_subscription_ended: {
      retention: 365.days,
      channels: %i[app],
      preference_defaults: {app: true, mail: false, push: false, discord: false}
    },
    # Mailed by default, as are the claim types below: each one changes or
    # threatens the fleet's address, and a manager who rarely signs in should
    # hear of it before the grace period is over, not after.
    fleet_rsi_verification_lost: {
      retention: 365.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { NotificationMailer.notification(notification).deliver_later },
      preference_defaults: {app: true, mail: true, push: false, discord: false}
    },
    fleet_fid_claim_opened: {
      retention: 365.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { NotificationMailer.notification(notification).deliver_later },
      preference_defaults: {app: true, mail: true, push: false, discord: false}
    },
    fleet_fid_claim_completed: {
      retention: 365.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { NotificationMailer.notification(notification).deliver_later },
      preference_defaults: {app: true, mail: true, push: false, discord: false}
    },
    fleet_fid_claim_cancelled: {
      retention: 365.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { NotificationMailer.notification(notification).deliver_later },
      preference_defaults: {app: true, mail: true, push: false, discord: false}
    },
    rsi_handle_verification_lost: {
      retention: 365.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { NotificationMailer.notification(notification).deliver_later },
      preference_defaults: {app: true, mail: false, push: false, discord: false}
    },
    # An officer asking one member to do something only they can, so it goes by
    # mail as well: the member is often one who stopped signing in.
    fleet_verification_requested: {
      retention: 90.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { NotificationMailer.notification(notification).deliver_later },
      preference_defaults: {app: true, mail: true, push: false, discord: false}
    },
    # The claim deadline runs from the moment of the win, so every channel the
    # winner might read is on by default, except push, which is opt-in for
    # every type. No mail: the winner already gets RaffleMailer#claim, which
    # carries the link the win is claimed with.
    raffle_won: {
      retention: 90.days,
      channels: %i[app push discord],
      preference_defaults: {app: true, push: false, discord: true}
    },
    # Sent to every user, so only the inbox is on by default: a mass mail or
    # push each time a raffle opens is what the opt-in exists to avoid.
    raffle_started: {
      retention: 30.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { NotificationMailer.notification(notification).deliver_later },
      preference_defaults: {app: true, mail: false, push: false, discord: false}
    },
    raffle_last_day: {
      retention: 7.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { NotificationMailer.notification(notification).deliver_later },
      preference_defaults: {app: true, mail: false, push: false, discord: false}
    },
    # An entrant whose account has only a placeholder address, so there is no
    # inbox to mail and the Discord DM is on by default instead.
    raffle_email_missing: {
      retention: 30.days,
      channels: %i[app push discord],
      preference_defaults: {app: true, push: false, discord: true}
    },
    # Mailed by default, unlike the mass types: it reaches only a donor whose
    # support ends in a few days, and an inbox they rarely open would tell them
    # after the perks are gone.
    supporter_coverage_ending: {
      retention: 14.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { NotificationMailer.notification(notification).deliver_later },
      preference_defaults: {app: true, mail: true, push: false, discord: false}
    },
    feedback_reply: {
      retention: 90.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { NotificationMailer.notification(notification).deliver_later },
      preference_defaults: {app: true, mail: true, push: false, discord: false}
    },
    # Mailed by default: an ended pledge or a lapsed Ko-fi subscription gets no
    # reminder beforehand, so for those donors this is the only word they get.
    supporter_coverage_ended: {
      retention: 30.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { NotificationMailer.notification(notification).deliver_later },
      preference_defaults: {app: true, mail: true, push: false, discord: false}
    },
    # Written by an admin and sent to everybody, which is why mail is off by
    # default: at ~57k confirmed readers an opt-out default is ~57k messages
    # per announcement. Discord is not offered at all -- the announcement
    # already goes to the updates channel as a post, and a DM to every reader
    # who linked an account would be the same message twice.
    announcement: {
      retention: 90.days,
      channels: %i[app mail push discord],
      mailer: ->(notification) { AnnouncementMailer.published(notification).deliver_later },
      preference_defaults: {app: true, mail: false, push: false, discord: false}
    }
  }.freeze

  before_validation :set_expires_at, on: :create

  # How long an archived notification is kept before it is deleted for good.
  # `expires_at` no longer ends a notification - it files it away, and this is
  # the term that ends it.
  ARCHIVE_RETENTION = 90.days

  scope :unread, -> { where(read_at: nil) }
  scope :read, -> { where.not(read_at: nil) }
  scope :inbox, -> { where(archived_at: nil) }
  scope :archived, -> { where.not(archived_at: nil) }
  scope :expired, -> { where(expires_at: ...Time.current) }
  scope :active, -> { where(expires_at: Time.current..) }
  scope :purgeable, -> { where(archived_at: ...ARCHIVE_RETENTION.ago) }
  # What each tab shows. Expiry files a notification into the archive, and the
  # cleanup job only writes that down once a day - so the tabs apply the same
  # rule themselves and a notification moves the moment its date passes.
  scope :pending, -> { inbox.active }
  scope :filed, -> { where(archived_at: ..Time.current).or(expired) }

  DEFAULT_SORTING_PARAMS = "created_at desc"
  # Title and type are columns of their own and already ransackable; only the
  # sort whitelist was missing, so an inbox could be read newest-first and no
  # other way.
  ALLOWED_SORTING_PARAMS = [
    "createdAt asc", "createdAt desc",
    "title asc", "title desc",
    "notificationType asc", "notificationType desc"
  ].freeze

  paginates_per 24

  ransack_alias :search, :title_or_body

  # Sortable rather than filterable: the inbox keeps what has not been read on
  # top, whichever way the client sorts underneath.
  ransacker :unread, type: :boolean do
    Arel.sql("notifications.read_at IS NULL")
  end

  def self.ransackable_attributes(_auth_object = nil)
    %w[notification_type read_at archived_at created_at title body search unread]
  end

  def self.ransackable_associations(_auth_object = nil)
    []
  end

  def self.type_config(type)
    TYPES.fetch(type.to_sym)
  end

  def self.retention_for(type)
    type_config(type)[:retention]
  end

  def self.channels_for(type)
    type_config(type)[:channels]
  end

  def self.mailer_for(type)
    type_config(type)[:mailer]
  end

  # Always a full channel set, whatever a type happens to configure: callers
  # build database rows from this and insert_all needs identical keys.
  def self.preference_defaults_for(type)
    NotificationPreference::CHANNEL_DEFAULTS.merge(
      type_config(type).fetch(:preference_defaults, {})
    )
  end

  # Retention files a notification into the archive rather than making it
  # vanish: the reader keeps a way to find it, and `purgeable` is what
  # eventually removes it. Runs daily, so a notification can sit in the inbox
  # for up to a day past its date - immaterial against retentions of a week and
  # up, and the alternative is a scope that hides rows the archive tab then has
  # to un-hide.
  def self.archive_expired!
    expired.inbox.in_batches(of: 1000).update_all(archived_at: Time.current, updated_at: Time.current)
  end

  def self.notify!(user:, type:, title:, body: nil, link: nil, icon: nil, record: nil)
    preference = NotificationPreference.for(user:, type:)

    notification = create!(
      user:,
      notification_type: type,
      title:,
      body:,
      link:,
      icon:,
      record:,
      read_at: preference.app? ? nil : Time.current
    )

    deliver_channels(notification, preference)

    notification
  end

  # Each channel on its own: a mailer that raises must not cost the reader the
  # push or the DM they also asked for.
  def self.deliver_channels(notification, preference)
    # Whether a tab of the reader's was in use when the toast went out, asked
    # now rather than when the push job runs: a tab opened in between never
    # got the toast.
    seen_in_app = deliver_channel(notification, :app) do
      next false unless preference.app?

      UserNotificationsChannel.broadcast_to(notification.user, notification.to_jbuilder_hash)
      UserPresence.active?(notification.user_id)
    end

    # A mail job renders in the locale it was enqueued in, so enqueueing it in
    # the reader's is what makes the whole mail -- greeting, buttons, subject --
    # theirs, whoever caused the notification.
    deliver_channel(notification, :mail) do
      if preference.mail?
        I18n.with_locale(notification.user.notification_locale) do
          mailer_for(notification.notification_type)&.call(notification)
        end
      end
    end

    deliver_channel(notification, :push) do
      ::Push::DeliverNotificationJob.perform_async(notification.id, seen_in_app == true) if preference.push?
    end

    deliver_channel(notification, :discord) do
      ::Discord::DeliverNotificationJob.perform_async(notification.id) if preference.discord?
    end
  end
  private_class_method :deliver_channels

  def self.deliver_channel(notification, channel)
    yield
  rescue => e
    Rails.logger.error("Notification #{channel} delivery failed for #{notification.id}: #{e.message}")
    nil
  end
  private_class_method :deliver_channel

  def read?
    read_at.present?
  end

  def archived?
    archived_at.present?
  end

  # What the reading pane counts down to once a notification is archived. Nil
  # while it is still in the inbox, where `expires_at` is the next date.
  def deletes_at
    archived_at && archived_at + ARCHIVE_RETENTION
  end

  def mark_as_read!
    update!(read_at: Time.current)
  end

  def mark_as_unread!
    update!(read_at: nil)
  end

  def archive!
    update!(archived_at: Time.current)
  end

  def unarchive!
    update!(archived_at: nil)
  end

  private def set_expires_at
    self.expires_at ||= Time.current + self.class.retention_for(notification_type)
  end
end
