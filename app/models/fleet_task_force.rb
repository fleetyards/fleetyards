# frozen_string_literal: true

require "lexorank/rankable"

# A group of the fleet's ships, stationed somewhere so ops there can field them
# without moving anything first. It holds ships, not people: an owner puts a
# ship in, and whoever flies it on the night is a question for the op.
class FleetTaskForce < ApplicationRecord
  has_paper_trail on: ::VersionedItem::RECORDED_EVENTS

  belongs_to :fleet, touch: true
  belongs_to :home_location, class_name: "Location", optional: true

  rank!(group_by: :fleet)

  has_many :fleet_task_force_vehicles, dependent: :destroy
  has_many :accepted_task_force_vehicles, -> { accepted }, class_name: "FleetTaskForceVehicle", inverse_of: :fleet_task_force
  has_many :vehicles, through: :accepted_task_force_vehicles

  AVAILABLE_PRIVILEGES = [
    "fleet:task_forces:manage"
  ].freeze

  # Arranging the fleet's ships is an officer's job; seeing where they are
  # needs nothing beyond membership, and putting a ship in is the owner's call.
  DEFAULT_PRIVILEGES = {
    admin: [],
    officer: ["fleet:task_forces:manage"],
    member: []
  }.freeze

  MANAGE_PRIVILEGES = ["fleet:manage", "fleet:task_forces:manage"].freeze

  DEFAULT_SORTING_PARAMS = "rank asc"

  validates :name,
    presence: true,
    length: {maximum: 255},
    uniqueness: {case_sensitive: false, scope: :fleet_id}

  # Two names the check above lets through can parameterize to one slug, which
  # the unique index would reject as a 500.
  validates :slug, uniqueness: {scope: :fleet_id}

  validates :short_description, length: {maximum: 255}, allow_blank: true
  validates :description, length: {maximum: 5000}, allow_blank: true

  validate :home_location_exists

  before_validation :update_slugs

  # Appended: a Task Force somebody has just made belongs at the end of the
  # order somebody else arranged.
  before_create :set_rank

  # The system the Task Force is stationed in, which is what an op's location
  # is matched against. A system named as the home is its own system.
  def home_system
    return if home_location.blank?

    (home_location.kind == "system") ? home_location : home_location.system
  end

  # The planet or moon the Task Force is stationed at: what orbits the star,
  # walked up to from a station, a city or an outpost. Lorville is Hurston,
  # Levski is Delamar. None for a Task Force stationed at a star or a system.
  def home_body
    location = home_location
    location = location.parent while location&.parent && !location.parent.kind.in?(%w[star system])
    location if location && !location.kind.in?(%w[star system])
  end

  private def home_location_exists
    return if home_location_id.blank? || home_location.present?

    errors.add(:home_location, :not_found)
  end

  private def set_rank
    return if rank.present?

    move_to_end
  end
end
