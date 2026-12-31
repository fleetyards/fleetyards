# frozen_string_literal: true

# A place in game the user saved in the overlay, which picks the id. Only they
# see it, unless they share it with the squad they are in: then its members do,
# for as long as both are in that squad.
class Marker < ApplicationRecord
  KINDS = %w[spot ship cave outpost wreck resource danger meeting].freeze

  MAX_PER_USER = 500
  # Everybody in the squad gets all of them.
  MAX_SHARED = 50
  MAX_NAME_LENGTH = 60
  MAX_NOTE_LENGTH = 200

  belongs_to :user
  belongs_to :location, optional: true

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
  after_commit :announce

  class << self
    # What the others in the user's squad share with it.
    def shared_with(user)
      squad = squad_of(user)
      return none if squad.nil?

      where(squad_code: squad.code, user_id: squad.member_ids - [user.id])
    end

    # Ends the sharing, so that joining again does not take it up again unasked.
    def left_squad(user_id, code)
      return if where(user_id:, squad_code: code).update_all(squad_code: nil, updated_at: Time.current).zero?

      announce(user_id, [code])
    end

    # Clients that miss it are late, but what they would have heard of is saved.
    def announce(user_id, squad_codes)
      MarkersChannel.announce(user_id, squad_codes)
    rescue Redis::BaseError => e
      Appsignal.report_error(e)
    end

    def squad_of(user)
      squad = Squad.find(Squad.current_code(user.id))
      squad if squad&.member?(user.id)
    end
  end

  # Returns why not, or nil.
  def share
    squad = Marker.squad_of(user)
    return :no_squad if squad.nil?
    return if squad_code == squad.code
    return :too_many if user.markers.where(squad_code: squad.code).count >= MAX_SHARED

    update!(squad_code: squad.code)
    nil
  end

  def unshare
    update!(squad_code: nil)
  end

  private def announce
    self.class.announce(user_id, [squad_code, squad_code_previously_was].compact.uniq)
  end

  private def find_location
    self.location = Markers::Place.new(near:, position:).location
  end

  private def marker_limit
    return unless user && user.markers.count >= MAX_PER_USER

    errors.add(:base, :marker_limit_reached, count: MAX_PER_USER)
  end
end
