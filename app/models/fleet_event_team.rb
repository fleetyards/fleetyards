# frozen_string_literal: true

class FleetEventTeam < ApplicationRecord
  include BuiltFromSquadron
  include BuiltFromFlight
  include BuiltFromTaskForce

  # A copy of a team that already holds its ships, made when a series is
  # split: it is not built from its source again.
  attr_accessor :duplicated

  belongs_to :fleet_event, touch: true
  belongs_to :source_team, class_name: "MissionTeam", optional: true
  has_many :fleet_event_ships, dependent: :destroy
  has_many :fleet_event_slots, as: :slottable, dependent: :destroy

  validates :title, presence: true

  # Members a flight or Task Force listed for its slots are offered them once
  # the copy is committed -- or, on an event that is not open yet, when it
  # opens. A Task Force's owners hear their ship is going at the same point.
  after_create_commit :invite_listed_candidates, unless: :duplicated
  after_create_commit :notify_task_force_owners, if: :source_task_force_id?, unless: :duplicated

  private def invite_listed_candidates
    (copied_flight_slots + copied_task_force_slots).each { |slot| FleetEvents::SlotInvites.new(slot).offer! }
  end

  # Whoever fields the team knows their own ship is going, now or when the
  # event opens.
  private def notify_task_force_owners
    if fielded_by
      FleetEventShip.unscoped.where(fleet_event_team_id: id, vehicle_id: fielded_by.vehicles.select(:id))
        .update_all(owner_notified_at: Time.current)
    end

    FleetTaskForces::FieldedNotice.deliver!(fleet_event)
  end

  default_scope -> { order(position: :asc) }

  private def squadron_fleet_id
    fleet_event&.fleet_id
  end
end
