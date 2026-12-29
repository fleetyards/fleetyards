# frozen_string_literal: true

# A call for help to the caller's squad, their friends and the fleets they
# picked, with or without a reward. The reward is a promise: it is paid between the players in
# game, and nothing here moves or checks any aUEC.
#
# It says where somebody is, so it lives for hours at most and its row for a
# day (Cleanup::BeaconsJob).
class Beacon < ApplicationRecord
  KINDS = %w[medical combat refuel transport cargo mining other].freeze
  OUTCOMES = %w[done cancelled].freeze

  MAX_NOTE_LENGTH = 200
  MAX_REWARD = 1_000_000_000
  MAX_HELPERS = 20
  MAX_FLEETS = 10
  TTL = 1.hour
  KEPT_FOR = 1.day

  belongs_to :user
  has_many :beacon_fleets, dependent: :delete_all
  has_many :fleets, through: :beacon_fleets
  has_many :responses, class_name: "BeaconResponse", dependent: :delete_all, inverse_of: :beacon

  normalizes :note, with: ->(note) { note.gsub(/[[:cntrl:]]/, " ").strip }

  validates :kind, inclusion: {in: KINDS}
  validates :outcome, inclusion: {in: OUTCOMES}, allow_nil: true
  validates :note, length: {maximum: MAX_NOTE_LENGTH}
  validates :reward, numericality: {only_integer: true, in: 1..MAX_REWARD}, allow_nil: true
  validates :helpers_wanted, numericality: {only_integer: true, in: 1..MAX_HELPERS}
  validates :user_id, uniqueness: {conditions: -> { where(closed_at: nil) }}, on: :create
  validate :somebody_to_ask, on: :create

  before_validation(on: :create) { self.expires_at ||= TTL.from_now }

  # Before the fleets go with the beacon: they still have to be told.
  before_destroy -> { @told_fleet_ids = beacon_fleets.pluck(:fleet_id) }, prepend: true
  after_commit :announce

  scope :active, -> { where(closed_at: nil).where("beacons.expires_at > ?", Time.current) }

  class << self
    # An expired beacon nobody closed must not keep its caller from sending the
    # next one: only one per user can be open.
    def close_expired(user)
      where(user:, closed_at: nil, expires_at: ..Time.current).update_all("closed_at = expires_at")
    end

    # After the user has joined or left a squad or fleet: who may see their open
    # beacon has changed, though the beacon has not, and so may have which ones
    # they can still come to, and who is told their name there. It must not fail
    # what caused it, which is saved already.
    def audience_changed(user_id)
      answered = BeaconResponse.where(user_id:, state: "coming").select(:beacon_id)
      active.where(user_id:).or(active.where(id: answered)).each do |beacon|
        beacon.release_helpers
        beacon.announce
      rescue ActiveRecord::ActiveRecordError, Redis::BaseError => e
        Appsignal.report_error(e)
      end
    end

    # After two users have become friends, or stopped being it. Whoever lost a
    # beacon is no longer among its audience, so both are told on their own.
    def friendship_changed(user_ids)
      user_ids.each { |user_id| audience_changed(user_id) }
      BeaconsChannel.tell(user_ids)
    rescue Redis::BaseError => e
      Appsignal.report_error(e)
    end

    # Which of these users the player shares a squad or fleet with, or is friends
    # with. The names of others who help would tell who the caller's friends are.
    def known_to(user, user_ids)
      return [] if user_ids.empty?

      squad = Squad.find(Squad.current_code(user.id))
      squad_ids = squad&.member?(user.id) ? squad.member_ids : []
      fleet_mates = FleetMembership.kept.accepted.where(user_id: user_ids, fleet_id: fleets_of(user).select(:id)).distinct.pluck(:user_id)
      user_ids & [*squad_ids, *user.friends.ids, *fleet_mates]
    end

    # The fleets a user can send to, and sees beacons of.
    def fleets_of(user)
      Fleet.kept.where(id: user.fleet_memberships.kept.accepted.select(:fleet_id))
    end

    # Open beacons of other players this one may see, newest first. Both ends
    # have to be friends, or in the squad or fleet, still: leaving ends what is
    # shared.
    def for(user)
      active.where.not(user_id: user.id).merge(to_squad_of(user).or(to_fleets_of(user)).or(to_friends_of(user))).order(created_at: :desc)
    end

    private def to_squad_of(user)
      squad = Squad.find(Squad.current_code(user.id))
      return none unless squad&.member?(user.id)

      where(squad_code: squad.code, user_id: squad.member_ids)
    end

    private def to_friends_of(user)
      where(friends: true, user_id: Friendship.partner_ids_for(user))
    end

    private def to_fleets_of(user)
      shared = BeaconFleet
        .joins("INNER JOIN beacons callers_beacon ON callers_beacon.id = beacon_fleets.beacon_id")
        .joins("INNER JOIN fleet_memberships callers ON callers.fleet_id = beacon_fleets.fleet_id AND callers.user_id = callers_beacon.user_id")
        .where(fleet_id: fleets_of(user).select(:id))
        .where("callers.aasm_state = 'accepted' AND callers.discarded_at IS NULL")

      where(id: shared.select(:beacon_id))
    end
  end

  def active?
    closed_at.nil? && expires_at.future?
  end

  def helpers
    responses.select(&:coming?)
  end

  def helper?(user)
    helpers.any? { |response| response.user_id == user.id }
  end

  def declined?(user)
    responses.any? { |response| response.user_id == user.id && response.declined? }
  end

  def full?
    helpers.size >= helpers_wanted
  end

  # True if it is over now, also when it already was.
  def close(outcome)
    with_lock { !active? || update(closed_at: Time.current, outcome: outcome.to_s) }
  end

  # Under the row's lock: two helpers answering at once cannot both take the
  # last place. Returns why not, or nil.
  def respond(user)
    with_lock do
      responses.reset
      next :closed unless active?
      next :declined if declined?(user)
      next if helper?(user)
      next :full if full?

      responses.find_or_initialize_by(user:).update!(state: "coming")
      responses.reset
      touch
      nil
    end
  end

  def withdraw(user)
    change_response(user, from: "coming", to: "withdrawn")
  end

  # The caller sends a helper away, who cannot answer this beacon again, not even
  # after stepping back a moment earlier.
  def decline(user)
    change_response(user, from: %w[coming withdrawn], to: "declined")
  end

  # A helper who can no longer see the beacon can't step back from it either, and
  # would keep somebody else from coming.
  def release_helpers
    helpers.map(&:user).reject { |helper| Beacon.for(helper).exists?(id) }.each { |helper| withdraw(helper) }
  end

  # Clients that miss it are late, but what they would have heard of is saved.
  def announce
    BeaconsChannel.announce(self)
  rescue Redis::BaseError => e
    Appsignal.report_error(e)
  end

  def told_fleet_ids
    @told_fleet_ids || beacon_fleets.map(&:fleet_id)
  end

  private def change_response(user, from:, to:)
    with_lock do
      response = responses.find_by(user:, state: from)
      next false if response.nil?

      response.update!(state: to)
      touch
    end
  end

  private def somebody_to_ask
    errors.add(:base, :nobody_to_ask) if squad_code.blank? && beacon_fleets.empty? && !(friends? && user&.friends&.exists?)
    errors.add(:base, :too_many_fleets, count: MAX_FLEETS) if beacon_fleets.size > MAX_FLEETS
  end
end
