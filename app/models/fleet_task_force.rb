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

  # The lineup: one ship per stationed vehicle, with the seats officers set up
  # on it. It follows what is stationed, so it is never edited ship by ship.
  has_one :mission_team, dependent: :destroy, inverse_of: :fleet_task_force

  has_many :sourced_fleet_event_teams, class_name: "FleetEventTeam", foreign_key: :source_task_force_id,
    inverse_of: :source_task_force, dependent: nil
  has_many :sourced_mission_teams, class_name: "MissionTeam", foreign_key: :source_task_force_id,
    inverse_of: :source_task_force, dependent: nil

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
  after_update :rename_team, if: :saved_change_to_name?

  # Appended: a Task Force somebody has just made belongs at the end of the
  # order somebody else arranged.
  before_create :set_rank
  after_create :team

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

  def team
    mission_team || create_team!
  end

  # Adds a ship for every vehicle stationed here, drops those whose vehicle
  # has left and keeps each ship's model the vehicle's own. A ship the
  # catalogue does not have in the game yet cannot be put in a lineup, so it
  # stays out until it is.
  def sync_lineup!
    lineup = team
    stationed = fleet_task_force_vehicles.accepted.includes(vehicle: :model).index_by(&:vehicle_id)

    MissionShip.where(mission_team: lineup).find_each do |ship|
      if stationed.key?(ship.vehicle_id)
        model_id = stationed[ship.vehicle_id].vehicle.model_id
        ship.update_columns(model_id:, updated_at: Time.current) if ship.model_id != model_id
      else
        ship.destroy!
      end
    end

    present = MissionShip.where(mission_team: lineup).pluck(:vehicle_id)
    position = (MissionShip.where(mission_team: lineup).maximum(:position) || -1) + 1

    stationed.each do |vehicle_id, entry|
      next if present.include?(vehicle_id)

      # Saved apart from the association, so a ship that fails validation is
      # not left behind in the loaded lineup to be rendered without an id.
      ship = MissionShip.new(mission_team: lineup, vehicle: entry.vehicle, position:)
      next unless ship.save

      # Now rather than on commit: a team copied from this lineup in the same
      # transaction has to find the pilot seat already there.
      ship.ensure_pilot_seat
      position += 1
    end

    lineup.mission_ships.reset
    lineup
  end

  # Whether the lineup no longer matches what is stationed: a ship deleted
  # from a hangar in bulk, or one whose model has since entered the game or
  # changed, is not announced through the stationed row.
  def lineup_stale?
    return true if mission_team.nil?

    ships = MissionShip.where(mission_team:).pluck(:vehicle_id, :model_id)
    stationed = fleet_task_force_vehicles.accepted.joins(:vehicle).pluck(:vehicle_id, "vehicles.model_id")
    return true if ships.any? { |vehicle_id, _| vehicle_id.nil? }

    ships.sort_by(&:to_s) != stationed.select { |_, model_id| Model.find_by(id: model_id)&.in_game? }.sort_by(&:to_s)
  end

  # Whether a ship of the lineup goes out with an op: it is still stationed
  # here and not in drydock.
  def fieldable_vehicle?(vehicle)
    return false if vehicle.blank?

    fleet_task_force_vehicles.accepted.where(vehicle_id: vehicle.id).where.not(readiness: "drydock").exists?
  end

  private def create_team!
    self.class.transaction(requires_new: true) { create_mission_team!(title: name, position: 0) }
    sync_lineup!
    mission_team
  rescue ActiveRecord::RecordNotUnique
    # Another request made it first.
    reload_mission_team
  end

  private def rename_team
    mission_team&.update!(title: name)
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
