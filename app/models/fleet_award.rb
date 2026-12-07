# frozen_string_literal: true

require "lexorank/rankable"

# Something a fleet recognises its members for: a qualification that opens
# event slots, a commendation for something done, or a step on a rank track.
class FleetAward < ApplicationRecord
  include ActiveStorageVariants

  has_paper_trail on: ::VersionedItem::RECORDED_EVENTS

  KINDS = %w[qualification commendation rank].freeze
  # How a member's awards are shown: ranks, then qualifications, then
  # commendations.
  DISPLAY_ORDER = %w[rank qualification commendation].freeze

  # Font Awesome names, so an award has a mark before anybody uploads one, plus
  # the ship glyphs the frontend draws itself. A list rather than free text,
  # because the frontend renders it as a class or a glyph.
  GLYPH_SYMBOLS = %w[idris gladius valkyrie].freeze

  SYMBOLS = (GLYPH_SYMBOLS + %w[
    award boxes-stacked bullseye-pointer calendar-star chalkboard-user
    container-storage crosshairs diamond-exclamation gem hand-holding-heart
    handshake-angle helmet-battle helmet-safety hourglass-clock kit-medical
    location-crosshairs medal money-bill-trend-up pallet-boxes person-military-rifle
    person-rifle pickaxe planet-ringed radar recycle ribbon rocket-launch route satellite-dish
    screwdriver-wrench shield-halved shuttle-space siren-on skull star
    star-of-life truck-container user-astronaut user-plus
  ]).freeze

  AVAILABLE_PRIVILEGES = [
    "fleet:awards:manage"
  ].freeze

  # Recognising members is what officers do; seeing the awards needs nothing
  # beyond membership.
  DEFAULT_PRIVILEGES = {
    admin: [],
    officer: ["fleet:awards:manage"],
    member: []
  }.freeze

  MANAGE_PRIVILEGES = ["fleet:manage", "fleet:awards:manage"].freeze

  belongs_to :fleet, touch: true
  belongs_to :fleet_award_track, optional: true, inverse_of: :fleet_awards

  has_many :fleet_membership_awards, dependent: :delete_all
  has_many :restricted_handbook_pages, class_name: "FleetHandbookPage", foreign_key: :min_fleet_award_id,
    inverse_of: :min_fleet_award, dependent: nil

  # Deleting the step would open a page it holds back to every member.
  before_destroy :check_restricted_handbook_pages, prepend: true

  alias_attribute :track_id, :fleet_award_track_id

  rank!(group_by: :rank_group)

  has_one_attached :icon

  validates :icon, no_vector_image: true

  trim_attachment :icon

  # Changing either would move an award that members already hold into
  # another list, or onto another ladder beside a step they also hold.
  attr_readonly :kind, :fleet_award_track_id

  validates :kind, inclusion: {in: KINDS}
  validates :name,
    presence: true,
    length: {maximum: 255},
    uniqueness: {case_sensitive: false, scope: %i[fleet_id fleet_award_track_id]}
  validates :description, length: {maximum: 5000}, allow_blank: true
  validates :color, format: {with: FleetSquadron::COLOR_FORMAT}, allow_blank: true
  validates :symbol, inclusion: {in: SYMBOLS}, allow_nil: true
  validates :discord_role_id, format: {with: ::Discord::ApiClient::SNOWFLAKE_FORMAT}, allow_nil: true

  validate :track_matches_kind
  validate :track_belongs_to_the_fleet

  scope :ordered, -> { order(:kind, :rank) }

  before_validation :set_rank_group, on: :create
  before_create :set_rank

  def rank?
    kind == "rank"
  end

  def qualification?
    kind == "qualification"
  end

  def commendation?
    kind == "commendation"
  end

  # Kind first, then each track's steps together in order.
  def display_sort_key
    [DISPLAY_ORDER.index(kind), rank_group.to_s, rank.to_s]
  end

  private def check_restricted_handbook_pages
    lock!
    return unless restricted_handbook_pages.exists?

    errors.add(:base, :restricts_handbook_pages)
    throw(:abort)
  end

  private def set_rank_group
    self.rank_group = rank? ? "track:#{fleet_award_track_id}" : "fleet:#{fleet_id}:#{kind}"
  end

  private def set_rank
    return if rank.present?

    move_to_end
  end

  private def track_matches_kind
    if rank?
      errors.add(:fleet_award_track, :blank) if fleet_award_track.blank?
    elsif fleet_award_track.present?
      errors.add(:fleet_award_track, :only_for_ranks)
    end
  end

  private def track_belongs_to_the_fleet
    return if fleet_award_track.blank? || fleet_award_track.fleet_id == fleet_id

    errors.add(:fleet_award_track, :not_this_fleets)
  end
end
