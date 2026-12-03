# frozen_string_literal: true

class MissionTeam < ApplicationRecord
  include BuiltFromSquadron
  include BuiltFromFlight
  include BuiltFromTaskForce

  belongs_to :mission, touch: true, optional: true
  belongs_to :fleet_squadron_flight, touch: true, optional: true, inverse_of: :mission_team
  belongs_to :fleet_task_force, touch: true, optional: true, inverse_of: :mission_team
  has_many :mission_ships, dependent: :destroy
  has_many :mission_slots, as: :slottable, dependent: :destroy

  validates :title, presence: true
  validate :has_one_owner

  default_scope -> { order(position: :asc) }

  # The template it belongs to, the flight or the Task Force -- exactly one.
  def fleet_id
    mission&.fleet_id || fleet_squadron_flight&.fleet_squadron&.fleet_id || fleet_task_force&.fleet_id
  end

  def flight
    fleet_squadron_flight
  end

  def task_force
    fleet_task_force
  end

  # A lineup kept standing between ops, flown in specific ships, as opposed to
  # a template that only describes the kinds of ship it wants.
  def standing?
    flight.present? || task_force.present?
  end

  private def squadron_fleet_id
    fleet_id
  end

  private def has_one_owner
    return if [mission_id, fleet_squadron_flight_id, fleet_task_force_id].count(&:present?) == 1

    errors.add(:base, :one_owner)
  end
end
