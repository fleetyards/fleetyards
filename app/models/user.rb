# frozen_string_literal: true

class User < ApplicationRecord
  paginates_per 24

  # A version of a user row holds their old email and username verbatim, so it
  # has to go when the account does.
  include ErasableVersionsConcern
  include RsiHandleVerificationConcern

  # Both columns were only ever written by the migration that added them -- the
  # `counter_cache: true` meant to maintain them sat on the `has_many` side,
  # where it does nothing. They are ignored here a release ahead of the
  # migration that drops them: the pre-deploy hook migrates before any new
  # container boots, so the release still serving traffic must already have
  # stopped selecting them.
  self.ignored_columns += %w[purchased_vehicles_count wanted_vehicles_count]

  attr_accessor :update_reason, :update_reason_description, :author_id

  # The signup opt-in. It only seeds the `model_on_sale` preference; the
  # preference is what decides delivery from then on.
  attr_accessor :sale_notify

  # Only an admin action sets `author_id`, so a change a user makes to their own
  # account files nothing -- this records what an admin did to somebody else's.
  #
  # `unconfirmed_email` is in the list because devise is `reconfirmable`: an
  # admin changing a confirmed user's address writes there and leaves `email`
  # alone until the user confirms, so versioning `email` by itself would record
  # the change nowhere. `email` still covers an account that was never confirmed,
  # where devise writes it directly.
  has_paper_trail on: %i[update],
    only: %i[
      username display_name email unconfirmed_email rsi_handle public_hangar
      public_hangar_loaners public_wishlist hide_owner tester maintainer
      friends_hangar friends_hangar_stats friends_wishlist show_online_status
    ],
    if: ->(record) { record.author_id.present? },
    meta: {
      author_id: :author_id,
      reason: :update_reason,
      reason_description: :update_reason_description
    }
  include UrlFieldConcern
  include ActiveStorageVariants
  include InventoryTransferParty
  include LinkedLocations
  include FeatureFlagActor

  links_location :current_system, foreign_key: :current_location_id, as: :current_location
  include Rails.application.routes.url_helpers

  geocoded_by :location
  after_validation :geocode, if: :will_save_change_to_location?
  before_validation :clear_coordinates, if: -> { will_save_change_to_location? && location.blank? }
  before_validation :match_current_system, if: -> { will_save_change_to_current_system? || will_save_change_to_current_location_id? }

  devise :two_factor_authenticatable, :two_factor_backupable, :recoverable, :trackable,
    :validatable, :confirmable, :rememberable, :timeoutable, :omniauthable,
    omniauth_providers: [:discord, :github, :twitch, :google, :bluesky, :citizenid, :patreon],
    authentication_keys: [:login], otp_secret_encryption_key: Rails.application.credentials.devise_otp_secret!,
    otp_backup_code_length: 10, otp_number_of_backup_codes: 10

  before_destroy :check_fleet_memberships
  before_destroy :preserve_payout_participant_names, prepend: true
  before_destroy :preserve_raffle_entries, prepend: true
  before_destroy :capture_discord_member_roles_revoke, prepend: true
  after_destroy_commit :revoke_discord_member_roles

  before_destroy :delete_vehicles
  has_many :vehicles, dependent: :destroy
  # After the ships, which point at the loadouts they fly.
  has_many :vehicle_loadouts, dependent: :destroy
  # Removed by the foreign key's cascade.
  has_one :game_state, class_name: "UserGameState", dependent: nil
  has_many :purchased_vehicles,
    -> { where(wanted: false) },
    class_name: "Vehicle",
    inverse_of: false
  has_many :wanted_vehicles,
    -> { where(wanted: true) },
    class_name: "Vehicle",
    inverse_of: false
  has_many :models,
    through: :vehicles
  has_many :vehicle_modules,
    through: :vehicles
  has_many :vehicle_upgrades,
    through: :vehicles
  has_many :manufacturers,
    through: :models
  has_many :public_vehicles,
    -> { where(wanted: false, public: true) },
    dependent: :destroy,
    class_name: "Vehicle",
    inverse_of: false
  has_many :public_models,
    class_name: "Model",
    through: :public_vehicles,
    source: :model,
    inverse_of: false
  has_many :fleet_memberships,
    -> { order(primary: :desc) },
    dependent: :destroy,
    inverse_of: false
  has_many :fleet_discord_role_holders, dependent: :delete_all
  has_many :kept_fleet_memberships,
    -> { kept.order(primary: :desc) },
    class_name: "FleetMembership",
    inverse_of: false
  has_many :fleets,
    -> { kept },
    through: :kept_fleet_memberships

  # The fleet this person's donations support, answerable before any donation
  # exists. Supporters::Linker stamps it onto a contribution the moment one is
  # matched to this account; the contribution keeps the authoritative answer
  # from then on, so changing this later does not rewrite past donations.
  belongs_to :supported_fleet, class_name: "Fleet", optional: true

  has_many :inventories, as: :holder, dependent: :destroy

  # The crafting recipes this person holds, and the ones they are after.
  # Personal like a hangar, and reaching a fleet only through the membership
  # that says it may -- see `FleetMembership#blueprints_filter`.
  has_many :user_blueprints, dependent: :destroy
  has_many :blueprints, -> { merge(UserBlueprint.owned) }, through: :user_blueprints
  has_many :wanted_blueprints, -> { merge(UserBlueprint.wanted) },
    through: :user_blueprints, source: :blueprint

  has_many :fleet_contract_assignments, dependent: :destroy
  has_many :fleet_contracts, through: :fleet_contract_assignments

  has_many :markdown_images, dependent: :nullify

  # Both directions of the same table, because a friendship is one row per
  # unordered pair -- see `PartyRelationship`. Nothing outside the inbox should
  # use either of these; `#friends` and `#friend_of?` read over both columns.
  has_many :sent_friend_requests,
    class_name: "Friendship",
    foreign_key: :requester_id,
    dependent: :destroy,
    inverse_of: :requester
  has_many :received_friend_requests,
    class_name: "Friendship",
    foreign_key: :addressee_id,
    dependent: :destroy,
    inverse_of: :addressee

  has_many :notifications, dependent: :delete_all
  has_many :notification_preferences, dependent: :delete_all
  has_many :push_subscriptions, dependent: :delete_all
  has_many :buyback_pledges, dependent: :delete_all
  has_many :hangar_pledge_items, dependent: :delete_all
  has_many :hangar_plans, dependent: :destroy
  has_many :fleetchart_layouts, dependent: :destroy
  has_many :saved_filters, dependent: :delete_all
  has_many :enemies, dependent: :delete_all
  has_many :markers, dependent: :destroy
  has_many :beacon_responses, dependent: :destroy
  has_many :beacons, dependent: :destroy
  has_many :feedbacks, dependent: :destroy
  has_many :outfits, dependent: :destroy
  belongs_to :default_outfit, class_name: "Outfit", optional: true
  has_many :character_faces, dependent: :destroy
  has_many :carts, dependent: :delete_all
  has_many :raffle_entries, dependent: :nullify
  has_many :cart_items, through: :carts

  has_many :oauth_applications, class_name: "Oauth::Application", as: :owner
  has_many :omniauth_connections, dependent: :destroy

  # Nullify, never destroy: a deleted account must not erase the bookkeeping for
  # money that was actually received.
  has_many :supporter_contributions, dependent: :nullify

  # Every one of these is an unqualified FK to users, so without a dependent
  # rule deleting an account raises InvalidForeignKey rather than going
  # through. check_fleet_memberships does not cover them -- a tour needs no
  # fleet at all.
  has_many :tours, foreign_key: :created_by_id, inverse_of: :created_by, dependent: :destroy
  has_many :payout_participants, dependent: :nullify
  has_many :added_payout_participants,
    class_name: "PayoutParticipant",
    foreign_key: :added_by_id,
    inverse_of: :added_by,
    dependent: :nullify
  has_many :recorded_payout_entries,
    class_name: "PayoutEntry",
    foreign_key: :recorded_by_id,
    inverse_of: :recorded_by,
    dependent: :nullify
  has_many :settled_payout_ledgers,
    class_name: "PayoutLedger",
    foreign_key: :settled_by_id,
    inverse_of: :settled_by,
    dependent: :nullify
  has_many :confirmed_payout_transfers,
    class_name: "PayoutTransfer",
    foreign_key: :confirmed_by_id,
    inverse_of: :confirmed_by,
    dependent: :nullify

  has_many :access_grants,
    class_name: "Oauth::AccessGrant",
    foreign_key: :resource_owner_id,
    dependent: :delete_all # or :destroy if you need callbacks

  has_many :access_tokens,
    class_name: "Oauth::AccessToken",
    foreign_key: :resource_owner_id,
    dependent: :delete_all # or :destroy if you need callbacks

  # Legacy Validation for exisiting short usernames
  validates :username,
    uniqueness: {case_sensitive: false},
    presence: true,
    format: {with: /\A[a-zA-Z0-9\-_]+\Z/},
    on: :update

  validates :username,
    uniqueness: {case_sensitive: false},
    length: {minimum: 3},
    presence: true,
    format: {with: /\A[a-zA-Z0-9\-_]{3,}\Z/},
    on: :create

  # The pages under /hangar/ that are not a user's hangar: a user given one of
  # these names would have their public hangar shadowed by the page.
  RESERVED_USERNAMES = %w[
    blueprints buybacks equipment fleetchart flair imports inventories paints plans preview ship-components
    stats transactions transfers upgrades wishlist
  ].freeze

  validate :username_not_a_route_name, if: :username_changed?

  DISPLAY_NAME_LIMIT = 50

  # Given to an account whose sign-in provider shares no email address.
  PLACEHOLDER_EMAIL_DOMAIN = "users.noreply.fleetyards.net"
  normalizes :display_name, with: ->(name) { name.squish.presence }
  validates :display_name, length: {maximum: DISPLAY_NAME_LIMIT}

  validates :email,
    uniqueness: {case_sensitive: false},
    presence: true

  attr_accessor :login

  before_validation :clean_username
  before_validation :set_normalized_login_fields
  before_validation :update_urls
  before_create :setup_otp_secret
  after_create :create_default_notification_preferences

  # Keyed on the columns rather than on Devise's after_confirmation hook, so an
  # account confirmed by assignment -- an OAuth signup, an admin, a backfill --
  # is covered as well as one that went through `confirm`.
  #
  # Reconfirmation changes both, so confirmed_at alone would be enough for it.
  # The email arm is for the case that changes only that: an admin moving an
  # account with skip_reconfirmation!.
  after_commit :link_supporter_contributions,
    if: -> {
      confirmed_at.present? &&
        (saved_change_to_confirmed_at? || saved_change_to_email?)
    }

  after_update :notify_user
  after_save :touch_fleet_memberships

  before_save -> { assign_attributes(active_week_streak: 0, last_active_week: nil) }, if: -> { will_save_change_to_tracking?(to: false) }

  # A plaque's picture is drawn once, in the owner's browser, with the owner's
  # name on it. Once that name changes, or the owner hides it, the picture is
  # wrong, and a shared link previews the ship instead until the plaque is
  # saved again. A captain written onto the plaque does not depend on it.
  after_update :purge_plaque_pictures,
    if: -> { saved_change_to_display_name? || saved_change_to_username? || saved_change_to_hide_owner? }

  # Turning the switch off has to reach the rosters already showing the dot, and
  # turning it back on has to bring it back — neither is a connection change, so
  # nothing else would broadcast it. Only worth sending while there is something
  # to correct.
  after_commit :broadcast_online_status_change,
    if: -> { saved_change_to_show_online_status? && ::UserPresence.online?(id) }

  has_one_attached :avatar
  validates :avatar, no_vector_image: true

  # Head-and-shoulders pictures of the default outfit, drawn in the browser,
  # kept beside the uploaded avatar so the user can switch between them.
  has_one_attached :character_avatar_helmet
  has_one_attached :character_avatar_bare
  validates :character_avatar_helmet, :character_avatar_bare, no_vector_image: true

  enum :avatar_source, {uploaded: 0, character_helmet: 1, character_bare: 2}, prefix: :avatar_from, validate: true

  AVATAR_PRELOADS = {
    avatar_attachment: :blob,
    character_avatar_helmet_attachment: :blob,
    character_avatar_bare_attachment: :blob
  }.freeze

  scope :with_avatars, -> { includes(AVATAR_PRELOADS) }

  before_save :stamp_character_avatars

  # The renders of the default outfit, nothing while they were drawn from
  # another one: they are kept, and come back if it is made the default again.
  def current_character_avatar(name)
    return if default_outfit_id.blank? || character_avatar_outfit_id != default_outfit_id

    attachment = public_send(name)
    attachment if attachment.attached?
  end

  # The picture shown wherever the user appears: the chosen render of the
  # default outfit, otherwise the upload.
  def shown_avatar
    render = case avatar_source
    when "character_helmet" then current_character_avatar(:character_avatar_helmet)
    when "character_bare" then current_character_avatar(:character_avatar_bare)
    end

    render || avatar
  end

  def current_character_avatar_helmet = current_character_avatar(:character_avatar_helmet)

  def current_character_avatar_bare = current_character_avatar(:character_avatar_bare)

  def change_default_outfit(outfit)
    return if default_outfit_id == outfit&.id

    update_columns(default_outfit_id: outfit&.id, updated_at: Time.current)
  end

  # For fragments keyed on something other than the user, which would keep an
  # avatar the user has since switched.
  def avatar_cache_key
    shown_avatar.attachment&.blob_id || "none"
  end

  DEFAULT_SORTING_PARAMS = "created_at desc"
  ALLOWED_SORTING_PARAMS = [
    "username asc", "username desc", "email asc", "email desc", "createdAt asc", "createdAt desc",
    "confirmedAt asc", "confirmedAt desc", "lastActiveAt asc", "lastActiveAt desc",
    "lastSignInAt asc", "lastSignInAt desc"
  ]

  ransack_alias :search, :username_or_email

  def self.ransackable_attributes(auth_object = nil)
    [
      "confirmed_at", "created_at", "current_sign_in_at", "discord", "display_name", "email",
      "hangar_updated_at", "homepage", "last_active_at", "last_sign_in_at", "locale",
      "id", "rsi_handle", "twitch", "updated_at", "username", "youtube",
      "search"
    ]
  end

  def self.ransackable_associations(auth_object = nil)
    [
      "fleet_memberships", "fleets", "manufacturers", "models", "public_models", "public_vehicles",
      "purchased_vehicles", "supporter_contributions", "vehicle_modules", "vehicle_upgrades",
      "vehicles", "wanted_vehicles"
    ]
  end

  def self.find_for_database_authentication(warden_conditions)
    conditions = warden_conditions.dup
    login = conditions.delete(:login)
    if login.present?
      where(conditions.to_h)
        .find_by(["normalized_username = :value OR normalized_email = :value", {value: login.downcase}])
    elsif conditions.key?(:username) || conditions.key?(:email)
      find_by(conditions.to_h)
    end
  end

  def self.authenticate(email, password)
    user = User.find_for_authentication(email: email)
    user&.valid_password?(password) ? user : nil
  end

  def self.confirmed
    where.not(confirmed_at: nil)
  end

  def self.with_real_email
    where.not("users.email LIKE ?", "%@#{PLACEHOLDER_EMAIL_DOMAIN}")
  end

  def self.unconfirmed
    where(confirmed_at: nil)
  end

  # Devise counts a sign-in on every authentication that is not a session fetch,
  # and with `remember_for` at six months against a two-hour session timeout,
  # most of those are the cookie proving who someone is again rather than anyone
  # signing in. Over one reporting window that was 433,159 writes to the busiest
  # table in the database, while the query that looks an account up by login ran
  # 27,858 times -- so about one in sixteen of them followed a password.
  #
  # Skipping the rest leaves `sign_in_count` counting what its name says, and
  # `last_sign_in_at` holding the last time someone really signed in. Nothing
  # loses "when was this account last used" -- that is `last_active_at`, which
  # every API client updates.
  def update_tracked_fields!(request)
    return if remembered_authentication?(request)

    super
  end

  private def remembered_authentication?(request)
    warden = request.env["warden"]
    return false if warden.nil?

    warden.winning_strategy.is_a?(Devise::Strategies::Rememberable)
  end

  # Everyone this user has an accepted friendship with, as a relation over a
  # subquery rather than an array of ids -- the bulk visibility filters compose
  # it into their own queries.
  # Whose hangar a given reader may see, as a scope rather than a predicate --
  # the multi-hangar embed asks it of a list of usernames at once, and asking
  # per user would be a query each. Mirrors `Public::UserPolicy#show?`, which is
  # what every single-user path goes through.
  scope :with_hangar_readable_by, ->(reader) {
    readable = where(public_hangar: true)
    next readable if reader.blank?

    readable.or(where(friends_hangar: true, id: ::Friendship.partner_ids_for(reader)))
  }

  # A Flipper feature read as a scope rather than as a predicate. The transfer
  # pickers are searched and paginated in SQL, so asking `Flipper.enabled?` per
  # row would filter one page at a time and leave the pagination header counting
  # rows it did not return.
  #
  # Only the gates that can be written as a query are read: the boolean, the
  # actor list, and the `testers` and `maintainers` groups, which are columns.
  # The `admins` group never matches a `User` at all. Neither percentage rollout
  # can be expressed -- one picks a fraction of actors, the other answers
  # differently per call for the same actor -- and both admit everybody rather
  # than nobody: offering somebody `TransferGate` may still refuse is the
  # harmless way round, and hiding somebody who can in fact receive is not.
  scope :with_feature, ->(name) {
    gates = Flipper.feature(name).gate_values

    next all if gates.boolean
    next all if gates.percentage_of_actors.to_i.positive?
    next all if gates.percentage_of_time.to_i.positive?

    actor_ids = gates.actors.filter_map do |value|
      value.delete_prefix("User;") if value.start_with?("User;")
    end

    scoped = where(id: actor_ids)
    scoped = scoped.or(where(tester: true)) if gates.groups.include?("testers")
    scoped = scoped.or(where(maintainer: true)) if gates.groups.include?("maintainers")
    scoped
  }

  def friends
    ::User.where(id: ::Friendship.partner_ids_for(self))
  end

  # The streak counts the weeks in a row the account was used, ending with
  # `last_active_week`. It is a count rather than a list of weeks, so it says
  # how regularly someone uses the site without keeping when they did.
  # Objecting to usage analytics leaves it at zero.
  #
  # The week is kept apart from `last_active_at` because other writers move
  # that timestamp without counting a week. The values are computed from the
  # row as stored, in one statement, and a request finishing after a newer one
  # writes nothing, so overlapping requests cannot roll the streak back.
  RECORD_ACTIVITY_SQL = <<~SQL.squish
    UPDATE users SET
      last_active_at = :now,
      active_week_streak = CASE
        WHEN tracking = false THEN 0
        WHEN last_active_week = CAST(:this_week AS date) THEN GREATEST(active_week_streak, 1)
        WHEN last_active_week = CAST(:last_week AS date) THEN active_week_streak + 1
        ELSE 1
      END,
      last_active_week = CASE WHEN tracking = false THEN NULL ELSE CAST(:this_week AS date) END
    WHERE id = :id AND (last_active_at IS NULL OR last_active_at < :now)
    RETURNING last_active_at, active_week_streak, last_active_week
  SQL

  def record_activity!(now = Time.current)
    this_week = now.to_date.beginning_of_week

    row = self.class.connection.select_one(
      self.class.sanitize_sql([RECORD_ACTIVITY_SQL, {id:, now:, this_week:, last_week: this_week - 1.week}])
    )
    return if row.nil?

    row.each { |name, value| self[name] = value }
    clear_attribute_changes(row.keys)
  end

  def friend_of?(other)
    ::Friendship.accepted_between?(self, other)
  end

  def friendship_with(other)
    ::Friendship.between(self, other)
  end

  def set_normalized_login_fields
    self.normalized_email = email.downcase
    self.normalized_username = username.downcase
  end

  def update_urls(force: false)
    %i[discord twitch youtube homepage].each do |field|
      send(:"#{field}=", ensure_valid_url(self, field, force:))
    end
  end

  def setup_otp_secret
    self.otp_secret = User.generate_otp_secret
  end

  def send_devise_notification(notification, *)
    devise_mailer.send(notification, self, *).deliver_later
  end

  # For text stored in a notification, which is written once per recipient.
  # `locale` already holds one of the app's own locales, so this only has to
  # survive a blank or a stale one -- I18n raises on an unavailable locale
  # rather than falling back.
  def notification_locale
    stored = locale.presence
    return I18n.default_locale if stored.blank?

    I18n.available_locales.map(&:to_s).include?(stored) ? stored.to_sym : I18n.default_locale
  end

  def shown_name
    display_name.presence || username
  end

  def public_hangar_url
    return short_public_hangar_url(username:) if Rails.configuration.app.short_domain.present?

    frontend_public_hangar_url(username:)
  end

  def citizenid_profile_url
    return unless rsi_handle_verified? && rsi_handle_verified_via_citizenid?

    connection = connection_for("citizenid")
    return if connection.blank?

    "#{Rails.configuration.app.citizenid[:issuer]}profile/#{connection.uid}"
  end

  def discord_profile_url
    connection = connection_for("discord")
    return if connection.blank?

    "https://discord.com/users/#{connection.uid}"
  end

  # detect rather than find_by: a user has at most a handful of connections, so
  # reading them from a preloaded association costs one query for all providers
  # instead of one per profile url - the fleet vehicle list asks every owner for
  # two of them.
  DATE_FORMATS = {
    "dmy_dots" => "dd.MM.yyyy",
    "dmy_slash" => "dd/MM/yyyy",
    "mdy_slash" => "MM/dd/yyyy",
    "ymd_dash" => "yyyy-MM-dd"
  }.freeze

  validates :date_format, inclusion: {in: DATE_FORMATS.keys}
  normalizes :hangar_default_sort, with: ->(sort) { sort.presence }
  validates :hangar_default_sort, inclusion: {in: Vehicle::ALLOWED_SORTING_PARAMS}, allow_nil: true
  validate :supported_fleet_is_one_of_mine

  # The rank is unique per owner, so it breaks the ties any other chosen order
  # leaves, and a page boundary always falls in the same place.
  def hangar_sorting_params
    return if hangar_default_sort.blank?

    sort = hangar_default_sort.underscore
    sort.start_with?("rank ") ? [sort] : [sort, "rank asc"]
  end

  def discord_uid
    connection_for("discord")&.uid
  end

  def calendar_feed_enabled?
    calendar_feed_token.present?
  end

  def ensure_calendar_feed_token!
    return calendar_feed_token if calendar_feed_token.present?

    update_column(:calendar_feed_token, self.class.generate_calendar_feed_token)
    calendar_feed_token
  end

  def rotate_calendar_feed_token!
    update_column(:calendar_feed_token, self.class.generate_calendar_feed_token)
    calendar_feed_token
  end

  def clear_calendar_feed_token!
    update_column(:calendar_feed_token, nil)
  end

  def self.generate_calendar_feed_token
    loop do
      token = SecureRandom.urlsafe_base64(32)
      break token unless exists?(calendar_feed_token: token)
    end
  end

  def hangar_share_enabled?
    hangar_share_token.present?
  end

  def hangar_share_token_matches?(token)
    return false if token.blank? || hangar_share_token.blank?

    ActiveSupport::SecurityUtils.secure_compare(hangar_share_token, token.to_s)
  end

  def ensure_hangar_share_token!
    return hangar_share_token if hangar_share_token.present?

    update_column(:hangar_share_token, self.class.generate_hangar_share_token)
    hangar_share_token
  end

  # Rotating replaces a link; it never brings back one the owner deleted.
  def rotate_hangar_share_token!
    return unless hangar_share_enabled?

    update_column(:hangar_share_token, self.class.generate_hangar_share_token)
    hangar_share_token
  end

  def clear_hangar_share_token!
    update_column(:hangar_share_token, nil)
  end

  def self.generate_hangar_share_token
    loop do
      token = SecureRandom.urlsafe_base64(32)
      break token unless exists?(hangar_share_token: token)
    end
  end

  def hangar_share_url
    return unless hangar_share_enabled?

    if Rails.configuration.app.short_domain.present?
      return short_public_hangar_url(username:, share: hangar_share_token)
    end

    frontend_public_hangar_url(username:, share: hangar_share_token)
  end

  private def connection_for(provider)
    omniauth_connections.detect { |connection| connection.provider == provider }
  end

  def public_wishlist_url
    return short_public_wishlist_url(username:) if Rails.configuration.app.short_domain.present?

    frontend_public_wishlist_url(username:)
  end

  def resend_confirmation
    return if confirmed?

    return if confirmation_sent_at.present? && confirmation_sent_at > 10.minutes.ago

    send_confirmation_instructions
  end

  def clean_username
    return if username.blank?

    self.username = username.strip
  end

  def oauth_only?
    !password_set_manually && omniauth_connections.any?
  end

  def placeholder_email?
    email.ends_with?("@#{PLACEHOLDER_EMAIL_DOMAIN}")
  end

  # The placeholder is an address nobody reads, so telling it about the change
  # would only bounce.
  private def send_email_changed_notification?
    super && !placeholder_email?
  end

  # The band this month's spend falls in: 1 from a euro, 2 from six, 3 from
  # twenty-six. Each has an insignia of its own.
  #
  # Thresholds are compared against amount_cents, which every importer has
  # already normalised to EUR -- the figure the platforms report is whatever
  # currency the donor paid in, and comparing those directly would make a tier
  # mean different things to different people.
  #
  # Whole euros, so anything between two bands stays in the lower one: five
  # euros fifty has not reached the six the second band asks for.
  SUPPORTER_TIERS = {1 => 100, 2 => 600, 3 => 2600}.freeze

  # Perks and the public badge both, and deliberately blind to anonymity.
  # Anonymity says whether a contribution is *named* on the supporters page --
  # SupporterContribution#public_name is where it is answered -- not whether the
  # person behind it may be known to support at all.
  # Loaded once because all three answers below are drawn from the same rows,
  # and the admin user list renders them thirty to a page: separate queries per
  # answer made that ninety round trips on a cold fragment cache.
  #
  # Safe to hold for the life of the instance: a contribution touches its user
  # when it changes, so the next request builds a new one.
  def active_supporter_contributions
    @active_supporter_contributions ||= begin
      today = Date.current

      # A caller rendering a list preloads the association -- the admin user
      # index does -- and filtering what is already in memory is what keeps
      # that one query rather than one per row.
      if supporter_contributions.loaded?
        supporter_contributions.select { |contribution| contribution.covers?(today) }
      else
        supporter_contributions.covering(today).to_a
      end
    end
  end

  # `reload` clears the association cache but not a plain ivar, so without this
  # a reloaded record keeps answering from the rows it read before.
  def reload(*)
    @active_supporter_contributions = nil

    super
  end

  # Maintainers run the raffles, so they may not win one. A placeholder address
  # counts as confirmed but has no inbox, so the claim mail could never arrive.
  def raffle_eligible?
    confirmed? && !placeholder_email? && !maintainer?
  end

  # A maintainer counts as an ongoing supporter at the highest tier, so every
  # perk and badge that asks these questions includes them without a branch of
  # its own -- the ones added later too.
  def supporter?
    maintainer? || active_supporter_contributions.any?
  end

  # 0 for everybody else, so callers can compare rather than branch on nil.
  #
  # Derived, never stored: it is a fact about this month's contributions and
  # would otherwise need recalculating every time one is added, edited, ended
  # or linked -- with nothing to notice when a recalculation was missed.
  def supporter_tier
    return SUPPORTER_TIERS.keys.max if maintainer?

    total = active_supporter_contributions.sum(&:amount_cents)

    SUPPORTER_TIERS.select { |_, cents| total >= cents }.keys.max || 0
  end

  # Whether any of it is a standing commitment rather than a one-off. Shown
  # beside the tier insignia rather than folded into it: the band is what was
  # given this month, and this is that it keeps coming -- promoting a recurring
  # contribution a band would make ten euros a month indistinguishable from
  # thirty once, which is the difference the marker exists to show.
  #
  # Source-blind, where the old rule looked only at Patreon: a standing pledge
  # is one whatever it was set up on.
  def supporter_recurring?
    maintainer? || active_supporter_contributions.any?(&:recurring?)
  end

  # The day the current run of support lapses, or nil when it does not lapse on
  # a date anybody can name -- either because there is nothing active, or
  # because an open-ended recurring pledge covers it and only ending that would
  # set a date. Read it next to `supporter?`, which separates those two.
  #
  # The latest date across the active contributions rather than the earliest:
  # support ends when the last of them does, not when the first one runs out.
  def supporter_until
    return if maintainer?

    dates = active_supporter_contributions.map(&:active_until)
    return if dates.empty? || dates.any?(&:nil?)

    dates.max
  end

  # What the fleet tier costs to hold for a month. There is one fleet tier -- it
  # is held or it is not -- so the amount buys duration rather than a rung.
  FLEET_TIER_MONTHLY_CENTS = 500

  # The day the fleet tier runs out. A donation buys whole months at
  # `FLEET_TIER_MONTHLY_CENTS` -- ten euros is two, seven is one, four is none --
  # counted from the day it was given, and each donation extends whatever the one
  # before it had already paid for.
  #
  # Rounded down, so a part month is not bought: the tier is held or it is not,
  # and half of it is not a thing anybody has.
  #
  # Nil for a standing pledge with no end date: it keeps paying, so there is no
  # day to name -- the same answer `supporter_until` gives. Nil too when nothing
  # has bought a whole month.
  #
  # Every contribution counts, not only this month's: the date is fixed when the
  # money arrives, so a donation from August still runs into October rather than
  # vanishing at the rollover.
  #
  # Unrelated to `supporter_tier`, which bands a single month's spend and says
  # nothing about duration. The two were one calculation for a while and read as
  # a contradiction; they answer different questions and are kept apart.
  #
  # A projection for an admin to read, not yet a fact about the account: nothing
  # here changes `supporter?`, `supporter_tier`, or what `monthly_total` reports
  # to the funding goal.
  def fleet_tier_until
    return if fleet_tier_ongoing?

    started = supporter_contributions.reject { |contribution| contribution.started_at > Date.current }

    # A pledge funds the month it is billed for and banks nothing, so it runs to
    # the day it stopped. Counting a month per month it ran would also multiply
    # the wrong figure: the importer overwrites one row with the latest amount,
    # so a patron who raised five euros to ten reads as having paid ten all
    # along.
    pledged_until = started
      .select { |contribution| ended_pledge_funding_the_tier?(contribution) }
      .map(&:ended_at)
      .max

    # Donations stack on top, from the later of their own day and whatever is
    # already paid for, so one arriving mid-run extends it rather than
    # overlapping it.
    started.reject(&:recurring?).sort_by(&:started_at).reduce(pledged_until) do |paid_until, contribution|
      months = contribution.amount_cents / FLEET_TIER_MONTHLY_CENTS
      next paid_until if months.zero?

      [contribution.started_at, paid_until].compact.max + months.months
    end
  end

  # A standing pledge that covers the monthly rate funds the fleet tier for as
  # long as it stands, so there is no day to name -- a Patreon patron holds it
  # while they are paying, not from the day they stop.
  #
  # Below the rate it funds nothing, the same as a donation under five euros:
  # two euros a month does not buy a five euro month. One dated in the future
  # funds nothing yet either -- `started_at` is free to be ahead of today.
  #
  # A maintainer holds it the way they hold the top supporter tier: ongoing, so
  # a donation from before the flag cannot name a past run-out day beside it.
  def fleet_tier_ongoing?
    return true if maintainer?

    supporter_contributions.any? do |contribution|
      contribution.recurring? &&
        contribution.ended_at.nil? &&
        contribution.started_at <= Date.current &&
        contribution.amount_cents >= FLEET_TIER_MONTHLY_CENTS
    end
  end

  private def ended_pledge_funding_the_tier?(contribution)
    contribution.recurring? &&
      contribution.ended_at.present? &&
      contribution.amount_cents >= FLEET_TIER_MONTHLY_CENTS
  end

  # Generated on first view rather than at sign-up, the way a fleet's calendar
  # feed token is: most accounts never donate, and an unused key is one more
  # secret to rotate for nothing.
  def ensure_claim_key!
    return claim_key if claim_key.present?

    # Two requests arriving together would otherwise both find nothing, both
    # generate, and the loser would be handed a key that no longer exists by the
    # time they copy it. `with_lock` re-reads the row inside the transaction.
    with_lock do
      update_column(:claim_key, self.class.generate_claim_key) if claim_key.blank?
    end

    claim_key
  end

  # Nil for anything not key-shaped, so a donation message with no key is not
  # mistaken for one naming an account that does not exist.
  def self.find_by_claim_key(value)
    key = SupporterClaimKey.normalize(value)
    return if key.blank?

    find_by(claim_key: key)
  end

  def self.generate_claim_key
    loop do
      key = SupporterClaimKey.generate
      break key unless exists?(claim_key: key)
    end
  end

  # A donation can arrive before its donor has an account, or before they have
  # confirmed it -- the linker only ever matches a confirmed address, so
  # confirmation is the moment an unlinked contribution becomes resolvable.
  # Reconfirmation runs this too, which covers somebody moving their account to
  # the address they donate from.
  private def link_supporter_contributions
    SupporterContribution
      .where(user_id: nil)
      .where(payer_email: ::Supporters::PayerEmail.variants(email))
      .find_each { |contribution| ::Supporters::Linker.call(contribution) }
  end

  def reset_password(new_password, new_password_confirmation)
    self.password_set_manually = true
    super
  end

  def update_with_password(params, *args)
    self.password_set_manually = true if params[:password].present?
    super
  end

  def confirm_access_token
    Digest::MD5.hexdigest(Digest::MD5.hexdigest(Rails.application.credentials.confirm_access_secret!) + Digest::MD5.hexdigest(id))
  end

  STAR_SYSTEMS = {
    "STANTON" => "Stanton",
    "PYRO" => "Pyro",
    "NYX" => "Nyx",
    "TERRA" => "Terra",
    "SOL" => "Sol",
    "MAGNUS" => "Magnus",
    "CASTRA" => "Castra",
    "BREMEN" => "Bremen",
    "ODIN" => "Odin",
    "TOHIL" => "Tohil",
    "VIRGIL" => "Virgil",
    "HADRIAN" => "Hadrian",
    "OSO" => "Oso",
    "CANO" => "Cano",
    "DAVIEN" => "Davien",
    "CROSHAW" => "Croshaw",
    "RHETOR" => "Rhetor",
    "KIEL" => "Kiel",
    "BAKER" => "Baker",
    "GOSS" => "Goss",
    "ELLIS" => "Ellis",
    "NEMO" => "Nemo",
    "COREL" => "Corel",
    "KILIAN" => "Kilian",
    "IDRIS" => "Idris",
    "CENTAURI" => "Centauri",
    "CATHCART" => "Cathcart",
    "NEXUS" => "Nexus",
    "VEGA" => "Vega",
    "TIBER" => "Tiber",
    "ORION" => "Orion",
    "CALIBAN" => "Caliban",
    "HORUS" => "Horus",
    "OSIRIS" => "Osiris",
    "KELLOG" => "Kellog",
    "CHARON" => "Charon",
    "HELIOS" => "Helios",
    "HADES" => "Hades",
    "NUL" => "Nul",
    "LEIR" => "Leir",
    "BANSHEE" => "Banshee",
    "FERRON" => "Ferron",
    "OBERON" => "Oberon",
    "ELYSIUM" => "Elysium",
    "VANGUARD" => "Vanguard",
    "VIKING" => "Viking",
    "TARANIS" => "Taranis",
    "FORA" => "Fora",
    "CHRONOS" => "Chronos",
    "BRANAUGH" => "Branaugh",
    "GENESIS" => "Genesis",
    "TYROL" => "Tyrol",
    "GLIESE" => "Gliese",
    "MIN" => "Min",
    "GARRON" => "Garron",
    "TANGA" => "Tanga",
    "BACCHUS" => "Bacchus",
    "TRISE" => "Trise",
    "KABAL" => "Kabal",
    "GURZIL" => "Gurzil",
    "OYA" => "Oya",
    "TAYAC" => "Tayac",
    "KALLIS" => "Kallis",
    "VECTOR" => "Vector",
    "TAMSA" => "Tamsa",
    "VAGABOND" => "Vagabond",
    "VENDETTA" => "Vendetta",
    "VERITAS" => "Veritas",
    "VERMILION" => "Vermilion",
    "VESPER" => "Vesper",
    "VIRGO" => "Virgo",
    "VOLT" => "Volt",
    "VOODOO" => "Voodoo",
    "VULTURE" => "Vulture",
    "ORETANI" => "Oretani",
    "GEDDON" => "Geddon",
    "KINS" => "Kins",
    "AYR'KA" => "Ail'ka",
    "EL'SIN" => "El'sin",
    "RIHLAH" => "R.il'a (Rihlah)",
    "KHABARI" => "K.ap'a'ri (Khabari)",
    "KAYFA" => "Kai'pua (Kayfa)",
    "INDRA" => "Kyuk'ya (Indra)",
    "VIRTUS" => "La'uo (Virtus)",
    "MARKAHIL" => "Malkail (Markahil)",
    "PALLAS" => "Th.us'ūng (Pallas)",
    "HADUR" => "Yā'mon (Hadur)",
    "EEALUS" => "Ē'aluth (Eealus)",
    "TAL" => "T.āl",
    "YULIN" => "Yulin"
  }.freeze

  attr_accessor :destroy_fleets

  # A ledger this account recorded money in still has to add up after they
  # leave, so their participant row stays and keeps the handle it was settled
  # under instead of becoming a nameless guest.
  private def preserve_payout_participant_names
    payout_participants.where(name: nil).update_all(name: username)
  end

  # A drawn raffle's order and its winners are public record, and a winner
  # whose account is gone may still claim before the deadline, so those entries
  # stay under the name they had. An entry in a raffle not drawn yet simply
  # leaves the raffle.
  private def preserve_raffle_entries
    raffle_entries.where(raffle_id: Raffle.where(drawn_at: nil).select(:id)).delete_all
    raffle_entries.update_all(username:)
  end

  # The fleet a donation supports when nothing else says otherwise: the explicit
  # choice, and failing that the fleet this person marked as their main one.
  #
  # Falling back to `primary` rather than to nothing is what makes the setting
  # work for somebody who never opens it. It is a designation they made
  # themselves -- one per account, enforced by FleetMembership#set_primary --
  # so it is a statement about which fleet is theirs, not a guess.
  def effective_supported_fleet_id
    supported_fleet_id.presence || primary_accepted_fleet_id
  end

  def effective_supported_fleet
    return supported_fleet if supported_fleet_id.present?

    ::Fleet.find_by(id: primary_accepted_fleet_id)
  end

  def supported_fleet_explicit?
    supported_fleet_id.present?
  end

  # Only an accepted, kept membership counts: a primary flag outlives the
  # membership it sits on being discarded.
  private def primary_accepted_fleet_id
    fleet_memberships.kept.accepted.find_by(primary: true)&.fleet_id
  end

  private def username_not_a_route_name
    errors.add(:username, :route_name) if RESERVED_USERNAMES.include?(username.to_s.downcase)
  end

  # Same rule the nomination on a contribution answers to, and checked only
  # while it is changing: somebody who later leaves the fleet must not have
  # every subsequent write to their account fail.
  private def supported_fleet_is_one_of_mine
    return if supported_fleet_id.blank?
    return unless will_save_change_to_supported_fleet_id?
    return if fleet_memberships.kept.accepted.exists?(fleet_id: supported_fleet_id)

    errors.add(:supported_fleet, :not_a_fleet_of_the_supporter)
  end

  # Runs before the memberships, connections and any fleets this user alone
  # administers are destroyed. A destroyed fleet leaves nothing to read its
  # guild and roles from, so they are snapshotted here as plain values.
  private def capture_discord_member_roles_revoke
    uid = omniauth_connections.find_by(provider: "discord")&.uid
    return if uid.blank?

    fleets = Fleet.where(id: fleet_memberships.select(:fleet_id)).includes(:fleet_notification_setting)
    snapshots = fleets.filter_map do |fleet|
      guild_id = fleet.fleet_notification_setting&.discord_guild_id
      next if guild_id.blank?

      [fleet.id, guild_id, ::Discord::MemberRoleSync.new(fleet: fleet, discord_uid: uid).managed_role_ids]
    end

    @discord_member_roles_revoke = [uid, fleets.map(&:id), snapshots]
  end

  private def revoke_discord_member_roles
    return if @discord_member_roles_revoke.blank?

    ::Discord::RevokeMemberRolesJob.perform_async(*@discord_member_roles_revoke)
  end

  # The bulk path the hangar's delete-all takes, before the dependent destroy
  # reaches the ships: a statement per dependent table, rather than a destroy,
  # its broadcasts and its reads for every ship.
  private def delete_vehicles
    Vehicle.delete_with_dependents(vehicles.ids)
    vehicles.reset
  end

  private def check_fleet_memberships
    permanent_memberships = fleet_memberships.kept.joins(:fleet_role).where(fleet_roles: {permanent: true})
    return unless permanent_memberships.exists?

    blocking_fleets = []
    fleets_to_destroy = []
    memberships_to_delete = []

    permanent_memberships.each do |membership|
      fleet = membership.fleet
      other_admin_exists = fleet.fleet_memberships.kept
        .joins(:fleet_role)
        .where(fleet_roles: {permanent: true})
        .where.not(id: membership.id)
        .exists?

      if other_admin_exists
        memberships_to_delete << membership
      elsif fleet.fleet_memberships.kept.count == 1 || destroy_fleets
        fleets_to_destroy << [membership, fleet]
      else
        blocking_fleets << fleet.name
      end
    end

    if blocking_fleets.any?
      errors.add(:base, :has_permanent_fleet_memberships, fleets: blocking_fleets.join(", "))
      throw(:abort)
    end

    memberships_to_delete.each { |membership| leave_with_account(membership) }
    fleets_to_destroy.each do |membership, fleet|
      leave_with_account(membership)
      fleet.destroy!
    end
    fleet_memberships.reload if memberships_to_delete.any? || fleets_to_destroy.any?
  end

  private def leave_with_account(membership)
    membership.leaving_with_account = true
    membership.destroy!
  end

  # Members whose text names a system we carry and nothing more -- "Stanton",
  # "nyx", "Pyro System" -- linked to it, their own text kept. "Stanton -
  # Lorville" says more than the system, so it stays theirs to pick.
  def self.link_typed_systems
    systems = Location.listed.current_version.where(kind: "system").pluck(:id, :name).each_with_object({}) do |(id, name), names|
      [name, name.to_s.delete_suffix(" System")].each { |variant| names[variant.to_s.strip.downcase] = id }
    end
    return 0 if systems.empty?

    where(current_location_id: nil).where.not(current_system: [nil, ""]).find_each.sum do |user|
      location_id = systems[user.current_system.strip.downcase]
      next 0 unless location_id

      user.update_columns(current_location_id: location_id, updated_at: Time.current)
      1
    end
  end

  # Every member linked to a place, set to the system that place is in now: a
  # load can move a place to another system without touching its users.
  def self.refresh_linked_system_codes
    where.not(current_location_id: nil).includes(current_location: :system).find_each.sum do |user|
      code = user.derived_current_system_code
      next 0 if code == user.current_system_code

      user.update_columns(current_system_code: code, updated_at: Time.current)
      1
    end
  end

  def derived_current_system_code
    return if current_system.blank?

    # A linked place answers for itself: Lorville is in Stanton, whatever the
    # text says.
    linked_system = (current_location&.kind == "system") ? current_location : current_location&.system
    input = (linked_system&.name&.delete_suffix(" System") || current_system).strip.downcase

    STAR_SYSTEMS.find do |code, name|
      input == code.downcase ||
        input == name.downcase ||
        name.downcase.include?(input) ||
        input.include?(name.downcase)
    end&.first
  end

  private def match_current_system
    self.current_system_code = derived_current_system_code
  end

  private def clear_coordinates
    self.latitude = nil
    self.longitude = nil
  end

  # One statement for all two dozen types. A `create!` each ran a uniqueness
  # SELECT before its INSERT -- 48 round trips on a signup -- and the row it
  # went looking for cannot be there: the user was created a moment ago, and
  # the (user_id, notification_type) pair is unique in the database.
  #
  # insert_all builds one statement from the first row's keys, so every row has
  # to carry the same ones. The defaults are merged onto a full set rather than
  # passed through as a type happens to configure them, and the timestamps are
  # set here because insert_all does not fill them in and the columns are NOT
  # NULL.
  private def create_default_notification_preferences
    now = Time.zone.now

    rows = Notification.notification_types.each_key.map do |type|
      defaults = if type == "model_on_sale" && ActiveModel::Type::Boolean.new.cast(sale_notify)
        {app: true, mail: true}
      else
        NotificationPreference.defaults_for(type)
      end

      NotificationPreference::CHANNEL_DEFAULTS
        .merge(defaults)
        .merge(user_id: id, notification_type: type, created_at: now, updated_at: now)
    end

    NotificationPreference.insert_all(rows)
  end

  private def touch_fleet_memberships
    fleet_memberships.update_all(updated_at: Time.zone.now)
  end

  private def purge_plaque_pictures
    vehicles.where(plaque_captain: nil).joins(:plaque_image_attachment).find_each do |vehicle|
      vehicle.plaque_image.purge_later
    end
  end

  # Through the same job a connection change goes through, so co-members and
  # friends get the redaction applied on the way out and admins do not.
  private def broadcast_online_status_change
    ::Presence::BroadcastTransitionJob.perform_async(
      id, ::Presence::BroadcastTransitionJob::REASON_PREFERENCE
    )
  end

  private def notify_user
    notify_two_factor_change if saved_change_to_otp_required_for_login?

    UserMailer.username_changed(email, username).deliver_later if saved_change_to_username?
  end

  private def notify_two_factor_change
    if otp_required_for_login?
      TwoFactorMailer.enabled(email, username).deliver_later
    else
      TwoFactorMailer.disabled(email, username).deliver_later
    end
  end

  def features
    Flipper.features.filter_map do |feature|
      Flipper.enabled?(feature.name, self) ? feature.name : nil
    end
  end

  def reset_otp
    update_column(:otp_required_for_login, false)
    update_column(:encrypted_otp_secret, nil)
    update_column(:encrypted_otp_secret_iv, nil)
    update_column(:encrypted_otp_secret_salt, nil)
    update_column(:otp_backup_codes, nil)
    update_column(:otp_secret, nil)
    update(otp_secret: User.generate_otp_secret)
  end

  ## TODO: remove once Deivse Two Factor upgrade to 5.x is done
  # Decrypt and return the `encrypted_otp_secret` attribute which was used in
  # prior versions of devise-two-factor
  # @return [String] The decrypted OTP secret
  private def legacy_otp_secret
    return nil unless self[:encrypted_otp_secret]
    return nil unless self.class.otp_secret_encryption_key

    hmac_iterations = 2000 # a default set by the Encryptor gem
    key = self.class.otp_secret_encryption_key
    salt = Base64.decode64(encrypted_otp_secret_salt)
    iv = Base64.decode64(encrypted_otp_secret_iv)

    raw_cipher_text = Base64.decode64(encrypted_otp_secret)
    # The last 16 bytes of the ciphertext are the authentication tag - we use
    # Galois Counter Mode which is an authenticated encryption mode
    cipher_text = raw_cipher_text[0..-17]
    auth_tag = raw_cipher_text[-16..]

    # this alrorithm lifted from
    # https://github.com/attr-encrypted/encryptor/blob/master/lib/encryptor.rb#L54

    # create an OpenSSL object which will decrypt the AES cipher with 256 bit
    # keys in Galois Counter Mode (GCM). See
    # https://ruby.github.io/openssl/OpenSSL/Cipher.html
    cipher = OpenSSL::Cipher.new("aes-256-gcm")

    # tell the cipher we want to decrypt. Symmetric algorithms use a very
    # similar process for encryption and decryption, hence the same object can
    # do both.
    cipher.decrypt

    # Use a Password-Based Key Derivation Function to generate the key actually
    # used for encryptoin from the key we got as input.
    cipher.key = OpenSSL::PKCS5.pbkdf2_hmac_sha1(key, salt, hmac_iterations, cipher.key_len)

    # set the Initialization Vector (IV)
    cipher.iv = iv

    # The tag must be set after calling Cipher#decrypt, Cipher#key= and
    # Cipher#iv=, but before calling Cipher#final. After all decryption is
    # performed, the tag is verified automatically in the call to Cipher#final.
    #
    # If the auth_tag does not verify, then #final will raise OpenSSL::Cipher::CipherError
    cipher.auth_tag = auth_tag

    # auth_data must be set after auth_tag has been set when decrypting See
    # http://ruby-doc.org/stdlib-2.0.0/libdoc/openssl/rdoc/OpenSSL/Cipher.html#method-i-auth_data-3D
    # we are not adding any authenticated data but OpenSSL docs say this should
    # still be called.
    cipher.auth_data = ""

    # #update is (somewhat confusingly named) the method which actually
    # performs the decryption on the given chunk of data. Our OTP secret is
    # short so we only need to call it once.
    #
    # It is very important that we call #final because:
    #
    # 1. The authentication tag is checked during the call to #final
    # 2. Block based cipher modes (e.g. CBC) work on fixed size chunks. We need
    #    to call #final to get it to process the last chunk properly. The output
    #    of #final should be appended to the decrypted value. This isn't
    #    required for streaming cipher modes but including it is a best practice
    #    so that your code will continue to function correctly even if you later
    #    change to a block cipher mode.
    cipher.update(cipher_text) + cipher.final
  end

  def to_json(*_args)
    to_jbuilder_json
  end

  # Renders are drawn from the default outfit of the moment they are saved.
  private def stamp_character_avatars
    return unless attachment_changes.key?("character_avatar_helmet") || attachment_changes.key?("character_avatar_bare")

    self.character_avatar_outfit_id = default_outfit_id
  end
end
