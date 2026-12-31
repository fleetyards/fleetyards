# frozen_string_literal: true

# A place in game the user saved in the overlay, which picks the id. Only they
# see it, unless they share it with the squad they are in, their friends or some
# of their fleets: then those do, for as long as both are in that squad or fleet,
# or are friends.
class Marker < ApplicationRecord
  KINDS = %w[spot ship cave outpost wreck resource danger meeting].freeze

  MAX_PER_USER = 500
  # Everybody they are shared with gets all of them.
  MAX_SHARED = 50
  # The latest of what others share: a player can be in several large fleets.
  MAX_SEEN = 500
  MAX_NAME_LENGTH = 60
  MAX_NOTE_LENGTH = 200

  belongs_to :user
  belongs_to :location, optional: true
  has_many :marker_fleets, dependent: :delete_all
  has_many :fleets, through: :marker_fleets

  normalizes :name, :note, :near, with: ->(text) { text.gsub(/[[:cntrl:]]/, " ").strip }

  validates :id, uniqueness: true, on: :create
  validates :name, presence: true, length: {maximum: MAX_NAME_LENGTH}
  validates :note, length: {maximum: MAX_NOTE_LENGTH}
  validates :near, length: {maximum: MAX_NAME_LENGTH}
  validates :kind, inclusion: {in: KINDS}
  validates :ship, format: {with: SquadStatus::CLASS_NAME}, allow_nil: true
  validates :position, presence: true
  validate :marker_limit, on: :create

  before_save :find_location, if: -> { near_changed? || position_changed? }
  # Before the fleets go with the marker: they still have to be told.
  before_destroy -> { @told_fleet_ids = fleet_ids }, prepend: true
  after_commit :announce

  class << self
    # What others share with the user. Both ends have to be friends, or in the
    # squad or fleet, still.
    def shared_with(user)
      where.not(user_id: user.id).merge(to_squad_of(user).or(to_fleets_of(user)).or(to_friends_of(user)))
    end

    # The markers the user shares with anybody.
    def shared_by(user)
      own = where(user_id: user.id)
      shared = own.where(friends: true).or(own.where(id: MarkerFleet.select(:marker_id)))
      squad = squad_of(user)
      squad ? shared.or(own.where(squad_code: squad.code)) : shared
    end

    # Leaving ends the sharing, so that joining again does not take it up again
    # unasked. It must not fail what caused it, which is saved already.
    def left_squad(user_id, code)
      return if where(user_id:, squad_code: code).update_all(squad_code: nil, updated_at: Time.current).zero?

      tell(user_id, squad_codes: [code])
    end

    def left_fleet(user_id, fleet_id)
      return if MarkerFleet.where(fleet_id:, marker_id: where(user_id:).select(:id)).delete_all.zero?

      tell(user_id, fleet_ids: [fleet_id])
    end

    # After two users have become friends, or stopped being it.
    def friendship_changed(user_ids)
      tell(*user_ids)
    end

    # Clients that miss it are late, but what they would have heard of is saved.
    def tell(*user_ids, squad_codes: [], fleet_ids: [])
      MarkersChannel.announce(user_ids:, squad_codes:, fleet_ids:)
    rescue Redis::BaseError => e
      Appsignal.report_error(e)
    end

    def squad_of(user)
      squad = Squad.find(Squad.current_code(user.id))
      squad if squad&.member?(user.id)
    end

    # The fleets a user can share with, and sees markers of.
    def fleets_of(user)
      Fleet.kept.where(id: user.fleet_memberships.kept.accepted.select(:fleet_id))
    end

    private def to_squad_of(user)
      squad = squad_of(user)
      squad ? where(squad_code: squad.code, user_id: squad.member_ids) : none
    end

    private def to_friends_of(user)
      where(friends: true, user_id: Friendship.partner_ids_for(user))
    end

    private def to_fleets_of(user)
      shared = MarkerFleet
        .joins("INNER JOIN markers owners_marker ON owners_marker.id = marker_fleets.marker_id")
        .joins("INNER JOIN fleet_memberships owners ON owners.fleet_id = marker_fleets.fleet_id AND owners.user_id = owners_marker.user_id")
        .where(fleet_id: fleets_of(user).select(:id))
        .where("owners.aasm_state = 'accepted' AND owners.discarded_at IS NULL")

      where(id: shared.select(:marker_id))
    end
  end

  # Shares it with exactly these, and nobody if there are none. Fleets the user
  # is not in are left out. Returns why not, or nil.
  def share_with(squad: false, friends: false, fleet_ids: [])
    code = Marker.squad_of(user)&.code if squad
    return :no_squad if squad && code.nil?

    fleets = Marker.fleets_of(user).where(id: fleet_ids).to_a
    anybody = code || friends || fleets.any?
    return :too_many if anybody && Marker.shared_by(user).where.not(id:).count >= MAX_SHARED

    @told_fleet_ids = self.fleet_ids | fleets.map(&:id)
    # Always a change to the marker itself, which is what tells the others.
    update!(squad_code: code, friends:, fleets:, updated_at: Time.current)
    nil
  end

  # Those who saw it before are told as well.
  private def announce
    told = @told_fleet_ids || fleet_ids
    @told_fleet_ids = nil
    friend_ids = (friends? || friends_previously_was) ? user.friends.ids : []

    self.class.tell(user_id, *friend_ids, squad_codes: [squad_code, squad_code_previously_was].compact.uniq, fleet_ids: told)
  end

  private def find_location
    self.location = Markers::Place.new(near:, position:).location
  end

  private def marker_limit
    return unless user && user.markers.count >= MAX_PER_USER

    errors.add(:base, :marker_limit_reached, count: MAX_PER_USER)
  end
end
