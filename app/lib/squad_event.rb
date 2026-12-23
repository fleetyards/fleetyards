# frozen_string_literal: true

# One fleet event a player is confirmed for, on one date, as a squad sees it:
# from shortly before the start until the end its members meet in one squad.
#
# It goes by the clock and not by the event's `active` status, which somebody
# has to set by hand and a recurring event only has once for the whole series.
class SquadEvent
  LEAD_TIME = 15.minutes
  LOOKAHEAD = 2.hours
  # For an event without an end.
  DEFAULT_DURATION = 4.hours
  # How far back a recurring signup is still looked at.
  MAX_AGE = 7.days
  STATUSES = %w[open locked active].freeze

  attr_reader :event, :occurrence_date, :starts_at, :title

  class << self
    # Running or about to start, soonest first.
    def for(user, now: Time.current)
      signups(user, now)
        .filter_map { |signup| build(signup.fleet_event, signup.occurrence_date) }
        .select { |entry| entry.ends_at > now && entry.starts_at <= now + LOOKAHEAD }
        .uniq(&:key)
        .sort_by(&:starts_at)
    end

    private def signups(user, now)
      dates = (now - MAX_AGE).to_date..(now + LOOKAHEAD).to_date

      FleetEventSignup.where(status: "confirmed")
        .joins(:fleet_membership, :fleet_event)
        .merge(user.fleet_memberships.kept.accepted)
        .merge(FleetEvent.active_status.where(status: STATUSES))
        .where(
          "(fleet_events.recurring IS TRUE AND fleet_event_signups.occurrence_date BETWEEN :first AND :last) OR " \
          "(fleet_events.recurring IS NOT TRUE AND fleet_events.starts_at BETWEEN :oldest AND :latest)",
          first: dates.first, last: dates.last, oldest: now - MAX_AGE, latest: now + LOOKAHEAD
        )
        .includes(fleet_event: :fleet)
    end

    private def build(event, date)
      return new(event, nil, event.starts_at, event.title) unless event.recurring?
      return if event.excluded_dates.map(&:to_date).include?(date)

      state = event.occurrence_state_for(date)
      starts_at = event.occurrence_starts_at(date)
      return if starts_at.nil? || state&.cancelled?

      new(event, date, starts_at, state&.title.presence || event.title)
    end
  end

  def initialize(event, occurrence_date, starts_at, title)
    @event = event
    @occurrence_date = occurrence_date
    @starts_at = starts_at
    @title = title
  end

  delegate :id, :fleet, to: :event

  def key
    [id, occurrence_date&.iso8601].compact.join(":")
  end

  def opens_at
    starts_at - LEAD_TIME
  end

  def ends_at
    duration = event.ends_at - event.starts_at if event.ends_at
    starts_at + (duration&.positive? ? duration : DEFAULT_DURATION)
  end

  def open?(now = Time.current)
    now >= opens_at && now < ends_at
  end

  def to_h
    {key:, id:, occurrence_date:, title:, ends_at: ends_at.utc.iso8601}
  end
end
