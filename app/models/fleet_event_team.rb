# frozen_string_literal: true

class FleetEventTeam < ApplicationRecord
  include BuiltFromSquadron
  include BuiltFromFlight
  include BuiltFromTaskForce

  belongs_to :fleet_event, touch: true
  belongs_to :source_team, class_name: "MissionTeam", optional: true
  has_many :fleet_event_ships, dependent: :destroy
  has_many :fleet_event_slots, as: :slottable, dependent: :destroy

  validates :title, presence: true

  # Members a flight or Task Force listed for its slots are offered them once
  # the copy is committed -- or, on an event that is not open yet, when it
  # opens. A Task Force's owners hear their ship is going at the same point.
  after_create_commit :invite_listed_candidates
  after_create_commit :notify_task_force_owners, if: :source_task_force_id?

  private def invite_listed_candidates
    (copied_flight_slots + copied_task_force_slots).each { |slot| FleetEvents::SlotInvites.new(slot).offer! }
  end

  private def notify_task_force_owners
    FleetTaskForces::FieldedNotice.deliver!(fleet_event, except_user_id: fielded_by&.id)
  end

  default_scope -> { order(position: :asc) }

  private def squadron_fleet_id
    fleet_event&.fleet_id
  end
end
