# frozen_string_literal: true

class FleetEvent < ApplicationRecord
  include AASM
  include ActiveStorageVariants

  paginates_per 24

  include LinkedLocations

  belongs_to :fleet, touch: true
  belongs_to :mission, optional: true
  links_location :location
  links_location :meetup_location
  belongs_to :created_by, class_name: "User"
  # The series this one continues, when it was split off as "this and
  # following". The two share a title, and this is what says they are one.
  belongs_to :split_from, class_name: "FleetEvent", optional: true
  has_many :split_successors, class_name: "FleetEvent", foreign_key: :split_from_id,
    inverse_of: :split_from, dependent: nil

  # A part removed from the middle of a split series hands its successors to
  # the part before it, so what is left still reads as one series.
  before_destroy -> { split_successors.update_all(split_from_id:) }

  has_many :fleet_event_teams, dependent: :destroy
  has_many :fleet_event_ships, through: :fleet_event_teams
  has_many :fleet_event_signups, dependent: :destroy
  has_many :fleet_event_admins, dependent: :destroy
  has_many :event_admin_users, through: :fleet_event_admins, source: :user
  has_many :fleet_event_occurrence_states, dependent: :destroy

  has_one :payout_ledger, as: :subject, dependent: :destroy

  has_one_attached :cover_image
  validates :cover_image, no_vector_image: true

  # The preset names a file under PRESET_COVER_DIR, so it is only ever a bare
  # file stem; a path could step out of that directory.
  PRESET_COVER_FORMAT = /\A[a-z0-9_-]+\z/i
  validates :cover_image_preset, format: {with: PRESET_COVER_FORMAT}, allow_blank: true

  enum :category, {
    other: 0,
    ship_combat: 1,
    ground_combat: 2,
    combined_combat: 3,
    mining: 4,
    salvage: 5,
    cargo_hauling: 6,
    exploration: 7
  }

  include SquadronRestrictable
  include DiscordPingable

  # "squadron" narrows it to the squadrons named in `fleet_squadrons`; see
  # SquadronRestrictable.
  VISIBILITIES = %w[members officers fleet squadron].freeze
  SIGNUP_APPROVALS = %w[direct confirmation_required].freeze
  # "biweekly" predates `recurrence_every` and is still accepted from API
  # clients; it is stored as weekly every 2.
  RECURRENCE_INTERVALS = %w[daily weekly biweekly monthly].freeze
  RECURRENCE_FREQUENCIES = %w[daily weekly monthly].freeze
  MAX_RECURRENCE_EVERY = 99
  UPCOMING_OCCURRENCES_LIMIT = 12

  validates :title, presence: true
  validates :starts_at, presence: true
  validates :timezone, presence: true
  validates :visibility, inclusion: {in: VISIBILITIES}
  validates :signup_approval, inclusion: {in: SIGNUP_APPROVALS}
  validates :recurrence_interval,
    inclusion: {in: RECURRENCE_INTERVALS},
    if: :recurring?
  validates :recurrence_interval, absence: true, unless: :recurring?
  validates :recurrence_every,
    numericality: {only_integer: true, in: 1..MAX_RECURRENCE_EVERY}
  validate :recurrence_count_or_until
  validate :recurrence_weekdays_are_weekdays

  before_validation :set_external_uid, on: :create
  before_validation :ensure_id, on: :create
  before_validation :default_cover_image_preset
  before_validation :normalize_timezone
  before_validation :normalize_recurrence
  before_save :update_slug
  after_save { @recurrence_weekdays_assigned = false }
  before_save :stamp_published_at, if: :will_save_change_to_status?

  # Slots a squadron's flight listed members for wait until the event is open:
  # an invitation to a draft would announce it. Flagged by the save that opens
  # it, because a touch later commits with that save's changes still on record.
  before_save -> { @opening = will_save_change_to_status?(to: "open") }
  after_commit :invite_slot_candidates, on: %i[create update], if: -> { @opening }
  after_rollback -> { @opening = false }

  scope :upcoming, -> { where("starts_at >= ?", Time.current).order(:starts_at) }
  scope :past, -> { where("starts_at < ?", Time.current).order(starts_at: :desc) }
  scope :active_status, -> { where(archived_at: nil) }
  scope :archived, -> { where.not(archived_at: nil) }

  # A recurring event keeps its whole series on the parent row, so filtering by
  # starts_at would drop a weekly op that began before the cutoff along with
  # every occurrence it still has ahead of it. Recurring rows are therefore only
  # excluded when the series can be shown to have finished; a count-bounded or
  # open-ended series stays, and its RRULE simply yields nothing in the past.
  scope :starting_after, ->(cutoff) {
    where(
      "(recurring IS NOT TRUE AND starts_at >= :cutoff) OR " \
      "(recurring IS TRUE AND (recurrence_until IS NULL OR recurrence_until >= :cutoff_date))",
      cutoff: cutoff, cutoff_date: cutoff.to_date
    )
  }

  AVAILABLE_PRIVILEGES = [
    "fleet:events:read",
    "fleet:events:create",
    "fleet:events:update",
    "fleet:events:delete",
    "fleet:events:manage"
  ].freeze

  DEFAULT_PRIVILEGES = {
    admin: [],
    officer: ["fleet:events:manage"],
    member: ["fleet:events:read"]
  }.freeze

  aasm column: :status, timestamps: true, whiny_transitions: false do
    state :draft, initial: true
    state :open
    state :locked
    state :active
    state :completed
    state :cancelled

    event :publish do
      transitions from: :draft, to: :open
    end

    event :lock_signups do
      transitions from: :open, to: :locked
    end

    event :unlock_signups do
      transitions from: :locked, to: :open
    end

    event :start do
      transitions from: [:open, :locked], to: :active
    end

    event :complete do
      transitions from: :active, to: :completed
    end

    event :cancel do
      transitions from: [:draft, :open, :locked, :active], to: :cancelled
    end
  end

  # The system the op takes place in, which is what the Task Forces stationed
  # there are matched against. A system named as the location is its own.
  def linked_system
    return if linked_location.blank?

    (linked_location.kind == "system") ? linked_location : linked_location.system
  end

  # Whether a member has said they will be there. Loaded once per occurrence,
  # since every ship of every team asks it about its owner. Without a date a
  # recurring event answers for any of its occurrences, as its slots do.
  def signed_up_user?(user_id, occurrence_date = nil)
    @signed_up_user_ids ||= {}
    @signed_up_user_ids[occurrence_date] ||= begin
      signups = fleet_event_signups.where(status: ATTENDING_SIGNUP_STATUSES)
      signups = signups.where(occurrence_date:) if occurrence_date || !recurring?
      signups.joins(:fleet_membership)
        .pluck("fleet_memberships.user_id")
        .to_set
    end

    @signed_up_user_ids[occurrence_date].include?(user_id)
  end

  ATTENDING_SIGNUP_STATUSES = %w[confirmed pending tentative].freeze

  def archived?
    archived_at.present?
  end

  # Event roles and authorship only count while the user is still in the
  # fleet: removal discards the membership but leaves both rows behind.
  def event_admin_role_for(user)
    return nil unless current_member?(user)

    admin_role_for(user)
  end

  def event_admin?(user)
    return false unless current_member?(user)

    admin_role_for(user) == "admin" || created_by_id == user.id
  end

  def event_moderator_or_admin?(user)
    return false unless current_member?(user)

    %w[admin moderator].include?(admin_role_for(user)) ||
      created_by_id == user.id
  end

  def archive!
    update!(archived_at: Time.current)
  end

  def unarchive!
    update!(archived_at: nil)
  end

  # Returns all slots across event teams and ships (polymorphic).
  def slots
    team_ids = fleet_event_teams.pluck(:id)
    ship_ids = fleet_event_ships.pluck(:id)

    FleetEventSlot.where(slottable_type: "FleetEventTeam", slottable_id: team_ids)
      .or(FleetEventSlot.where(slottable_type: "FleetEventShip", slottable_id: ship_ids))
  end

  def signups_count
    fleet_event_signups.where.not(status: "withdrawn").attendee_count
  end

  def past?
    reference = ends_at.presence || starts_at
    reference.present? && reference < Time.current
  end

  def signups_open?
    status == "open" && !past?
  end

  # Every one of these is already ransackable and already emits an ORDER BY --
  # what was missing is the list saying which a client may ask for, so the
  # controller had nothing to filter an arbitrary attribute against.
  DEFAULT_SORTING_PARAMS = "starts_at asc"
  ALLOWED_SORTING_PARAMS = [
    "title asc", "title desc",
    "startsAt asc", "startsAt desc",
    "status asc", "status desc",
    "category asc", "category desc",
    "createdAt asc", "createdAt desc"
  ].freeze

  def self.ransackable_attributes(_auth_object = nil)
    %w[title slug fleet_id mission_id status starts_at ends_at category scenario archived_at created_at updated_at]
  end

  def self.ransackable_associations(_auth_object = nil)
    %w[fleet mission created_by fleet_event_teams]
  end

  # Spawns a new event from a mission template, snapshotting the team/ship/slot tree.
  def self.from_mission!(mission, attrs = {})
    transaction do
      event = mission.fleet.fleet_events.new(
        attrs.reverse_merge(
          mission_id: mission.id,
          description: mission.description,
          briefing: nil,
          category: mission.category,
          scenario: mission.scenario,
          cover_image_preset: mission.cover_image_preset
        )
      )
      # The date is the one the organiser sees: a start late in their evening
      # is already the next day in UTC.
      event.title = default_title(mission, event.starts_at&.in_time_zone(event.recurrence_time_zone)) if event.title.blank?
      event.save!

      MissionTeams::Copier.preload(mission.mission_teams).order(:position).each do |team|
        event_team = event.fleet_event_teams.create!(
          source_team_id: team.id,
          fleet_squadron_id: team.fleet_squadron_id,
          title: team.title,
          description: team.description,
          position: team.position
        )

        MissionTeams::Copier.new(team, event_team).copy!
      end

      event
    end
  end

  def self.default_title(mission, starts_at)
    date_str = starts_at ? starts_at.strftime("%b %-d, %Y") : "TBD"
    "#{mission.title} — #{date_str}"
  end

  # Returns occurrence start times falling within [from, to]. For
  # one-off events this is `[starts_at]` if it lies in the range.
  # Recurring events are expanded forward from `starts_at` honouring
  # `recurrence_until`, `recurrence_count`, and `excluded_dates`; an
  # excluded date still counts towards `recurrence_count`, as EXDATE does
  # against COUNT in the calendar feed. Without `to` the range is open-ended,
  # so it needs `take` or a series that ends.
  def occurrences(from:, to: nil, include_excluded: false, take: nil)
    from = from.to_time
    to = to&.to_time
    return [] if starts_at.blank?

    unless recurring?
      return (starts_at >= from && (to.nil? || starts_at <= to)) ? [starts_at] : []
    end

    return [] unless RECURRENCE_FREQUENCIES.include?(recurrence_frequency)

    limit = recurrence_count.presence
    # Date#end_of_day resolves in Time.zone, so the cutoff used to follow the
    # server's zone rather than the event's. in_time_zone on the date puts
    # midnight in the event's zone first, so this is the inclusive local
    # end-of-day an organiser means by "repeats until".
    until_time = recurrence_until&.in_time_zone(recurrence_time_zone)&.end_of_day
    excluded = excluded_dates.map { |d| d.is_a?(String) ? Date.parse(d) : d }.to_set

    result = []
    emitted = 0
    each_recurrence_start do |local|
      break if to && local > to
      break if limit && emitted >= limit
      break if until_time && local > until_time

      emitted += 1
      # Occurrence dates are keyed in Time.zone everywhere they are stored
      # (signups, occurrence states, excluded dates), so the result is handed
      # back in that zone rather than the event's.
      cursor = local.in_time_zone(Time.zone)
      next if cursor < from
      next if !include_excluded && excluded.include?(cursor.to_date)

      result << cursor
      break if take && result.size >= take
    end

    result
  end

  # "biweekly" rows written before `recurrence_every` existed read as weekly
  # every 2 until their next save normalises them.
  def recurrence_frequency
    (recurrence_interval == "biweekly") ? "weekly" : recurrence_interval
  end

  def recurrence_step
    (recurrence_interval == "biweekly") ? 2 : recurrence_every.to_i.clamp(1, MAX_RECURRENCE_EVERY)
  end

  # The weekdays a weekly series falls on, in the event's zone (0 = Sunday).
  # Empty means the weekday of `starts_at` alone.
  def recurrence_weekdays=(days)
    @recurrence_weekdays_assigned = true
    super
  end

  def recurrence_days
    return [] unless recurrence_frequency == "weekly"

    days = Array(recurrence_weekdays).map(&:to_i)
    return [] if days.empty?

    (days + [recurrence_start_wday]).compact.uniq.sort
  end

  # Returns the soonest occurrence at or after `after`, or nil if the
  # series has ended. There is no horizon: an every-N series can go years
  # between occurrences.
  def next_occurrence(after: Time.current)
    occurrences(from: after, take: 1).first
  end

  # When the occurrence keyed by `date` starts, or nil if the series has none
  # on that day.
  def occurrence_starts_at(date)
    day = date.in_time_zone(Time.zone)
    occurrences(from: day.beginning_of_day, to: day.end_of_day, include_excluded: true).first
  end

  # Both write the whole array, so the row lock (which also reloads it) keeps a
  # skip and a restore landing at the same time from dropping each other's date.
  def skip_occurrence!(date)
    return if date.blank?
    parsed = date.is_a?(Date) ? date : Date.parse(date.to_s)

    with_lock do
      update!(excluded_dates: excluded_dates + [parsed]) unless excluded_dates.include?(parsed)
    end
  end

  def unskip_occurrence!(date)
    return if date.blank?
    parsed = date.is_a?(Date) ? date : Date.parse(date.to_s)

    with_lock do
      update!(excluded_dates: excluded_dates - [parsed]) if excluded_dates.include?(parsed)
    end
  end

  def end_series_at!(date)
    return if date.blank?
    parsed = date.is_a?(Date) ? date : Date.parse(date.to_s)
    update!(recurrence_until: until_before(parsed))
  end

  # The `recurrence_until` that ends the series just before its occurrence on
  # `date`. Occurrence dates are keyed in Time.zone while `recurrence_until` is
  # read in the event's zone, so for a series whose local date differs from
  # its key the day before the key would keep that occurrence or drop the one
  # before it.
  def until_before(date)
    occurrence = occurrence_starts_at(date)
    return date - 1.day if occurrence.nil?

    occurrence.in_time_zone(recurrence_time_zone).to_date - 1.day
  end

  # A window wide enough that a series every few months still shows its next
  # few dates, while a daily one stops at the limit.
  def upcoming_occurrences(limit: UPCOMING_OCCURRENCES_LIMIT)
    return [] unless recurring? && RECURRENCE_FREQUENCIES.include?(recurrence_frequency)

    unit = {"daily" => :days, "weekly" => :weeks, "monthly" => :months}.fetch(recurrence_frequency)
    horizon = [12.weeks, (recurrence_step * 4).public_send(unit)].max
    occurrences(from: Time.current, to: horizon.from_now, include_excluded: true).first(limit)
  end

  # Find or build the per-occurrence state row for a given date. nil-safe.
  def occurrence_state_for(date, build: false)
    return nil if date.blank?
    parsed = date.is_a?(Date) ? date : Date.parse(date.to_s)
    state = fleet_event_occurrence_states.find_by(occurrence_date: parsed)
    return state if state
    build ? fleet_event_occurrence_states.build(occurrence_date: parsed) : nil
  end

  # `timezone` is only checked for presence, so a name ActiveSupport does not
  # know falls back to UTC rather than raising on every read of the series.
  def recurrence_time_zone
    ActiveSupport::TimeZone[timezone.to_s] ? timezone : "UTC"
  end

  private def recurrence_start_wday
    starts_at&.in_time_zone(recurrence_time_zone)&.wday
  end

  # Yields every candidate start, in order, without end. Stepping from
  # `starts_at` rather than from the previous occurrence keeps a monthly series
  # on the 31st from settling on the 28th after February.
  #
  # Weekdays are the event's own, so that pattern is laid out in its zone. A
  # plain interval still steps in Time.zone: the occurrence dates stored on
  # signups, overrides and skipped dates were keyed that way, and stepping in
  # the event's zone would move a series near midnight onto other dates.
  private def each_recurrence_start
    step = recurrence_step
    days = recurrence_days

    if days.any?
      local_start = starts_at.in_time_zone(recurrence_time_zone)
      # Weeks start on Monday (WKST=MO in the feed), so "every 2 weeks on
      # Tue + Thu" pairs the same days in Fleetyards and calendar clients.
      week_start = local_start.to_date.beginning_of_week(:monday)
      offsets = days.map { |wday| (wday - 1) % 7 }.sort

      (0..).each do |week|
        base = week_start + (week * step).weeks
        offsets.each do |offset|
          date = base + offset
          candidate = local_start.change(year: date.year, month: date.month, day: date.day)
          yield candidate unless candidate < local_start
        end
      end
    else
      unit = {"daily" => :days, "weekly" => :weeks, "monthly" => :months}.fetch(recurrence_frequency)
      (0..).each { |index| yield starts_at + (index * step).public_send(unit) }
    end
  end

  # Browsers only know IANA names, so a Rails alias such as
  # "Eastern Time (US & Canada)" is stored as the zone it stands for. Otherwise
  # the server would read the alias's offset while a browser, unable to resolve
  # it, would show and enter the event's times in UTC.
  private def normalize_timezone
    return if timezone.blank? || TZInfo::Timezone.all_identifiers.include?(timezone)

    iana = ActiveSupport::TimeZone::MAPPING[timezone]
    self.timezone = iana if iana
  end

  private def normalize_recurrence
    unless recurring?
      self.recurrence_every = 1
      self.recurrence_weekdays = []
      return
    end

    if recurrence_interval == "biweekly"
      self.recurrence_interval = "weekly"
      self.recurrence_every = 2
    end

    drop_moved_start_wday unless @recurrence_weekdays_assigned

    days = recurrence_days
    self.recurrence_weekdays = (days == [recurrence_start_wday]) ? [] : days
  end

  # A stored multi-day list includes the start weekday, so moving the start
  # without restating the weekdays would keep the old start day as well. An
  # assigned list is taken as meant, even when it equals the stored one.
  private def drop_moved_start_wday
    return if new_record? || starts_at_in_database.nil?
    return unless will_save_change_to_starts_at? || will_save_change_to_timezone?

    zone = ActiveSupport::TimeZone[timezone_in_database.to_s] ? timezone_in_database : "UTC"
    previous_wday = starts_at_in_database.in_time_zone(zone).wday
    return if previous_wday == recurrence_start_wday

    write_attribute(:recurrence_weekdays, Array(recurrence_weekdays) - [previous_wday])
  end

  private def recurrence_weekdays_are_weekdays
    return if Array(recurrence_weekdays).all? { |day| day.is_a?(Integer) && day.between?(0, 6) }

    errors.add(:recurrence_weekdays, :inclusion)
  end

  private def recurrence_count_or_until
    return unless recurrence_count.present? && recurrence_until.present?
    errors.add(:base, :recurrence_count_xor_until)
  end

  private def invite_slot_candidates
    @opening = false
    FleetEvents::SlotInvites.offer_all!(self)
    FleetTaskForces::FieldedNotice.deliver!(self)
  end

  # `open_at` is written by aasm on every transition into `open`, so unlocking
  # signups moves it. This one is set on the first publish and never again,
  # which is what a lead time has to measure against. Taken from `open_at`
  # rather than the clock, which may have ticked past a second since aasm set it.
  private def stamp_published_at
    return unless status == "open"

    self.published_at ||= open_at || Time.current
  end

  private def set_external_uid
    self.external_uid ||= SecureRandom.uuid
  end

  private def ensure_id
    self.id ||= SecureRandom.uuid
  end

  # Slugs are prefixed with the first segment of the event id. The prefix
  # alone guarantees uniqueness within a fleet, so any title-based collisions
  # disappear and URLs read as `<short-id>-<title>` (similar to GitHub issues).
  private def update_slug
    base = generate_slug(title)
    prefix = id.to_s.split("-").first
    candidate = prefix.present? ? "#{prefix}-#{base}" : base
    return if slug == candidate

    self.slug = candidate
  end

  # When the form doesn't pick a preset, default to the category's base
  # asset. Mirrors the frontend useMissionCover fallback so the same cover
  # appears in the UI, the OG image, and the Discord push.
  private def default_cover_image_preset
    return if cover_image_preset.present?
    return if category.blank?

    self.cover_image_preset = category.to_s
  end

  PRESET_COVER_DIR = "images/missions"

  # The art the event shows without an uploaded cover, as the asset path the
  # frontend bundles it under. It follows the frontend's useMissionCover chain:
  # the preset someone picked, then the category's own. Checked again here
  # because rows saved before the validation are not.
  def preset_cover_path
    preset_cover&.first
  end

  def preset_cover_file
    preset_cover&.last
  end

  private def preset_cover
    [cover_image_preset.presence, category.to_s.presence].compact
      .grep(PRESET_COVER_FORMAT)
      .flat_map { |stem| %w[jpg jpeg png].map { |ext| "#{PRESET_COVER_DIR}/#{stem}.#{ext}" } }
      .lazy
      .filter_map { |path| (file = BundledAsset.file(path)) && [path, file] }
      .first
  end

  # Readable by anybody, not only the fleet's members.
  def public_event?
    visibility == "fleet"
  end

  def officers_only?
    visibility == "officers"
  end

  # Whether everybody on the fleet's Discord server may read about it. A
  # scheduled event and the fleet's channel both reach the whole server, so an
  # event kept to squadrons or to officers goes to their own channels instead.
  def discord_guild_wide?
    !squadron_restricted? && !officers_only?
  end

  # Published once its start had already passed, a one-off was announced
  # nowhere. True right after the save that moves such a start into the future.
  # A series is left out: publishing it announces its next occurrence, however
  # long ago it first started.
  def announcement_due_after_reschedule?
    return false unless saved_change_to_starts_at?
    return false unless open? || locked?
    return false if recurring_before_last_save || published_at.nil?

    starts_at_before_last_save <= published_at && starts_at.future?
  end

  private def admin_role_for(user)
    fleet_event_admins.find_by(user_id: user.id)&.role
  end

  private def current_member?(user)
    user.present? && fleet.fleet_memberships.kept.accepted.exists?(user_id: user.id)
  end
end
