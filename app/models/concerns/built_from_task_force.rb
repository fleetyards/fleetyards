# frozen_string_literal: true

# A team on an event or event template that starts out as a Task Force's
# lineup: its ships and seats are copied in when the team is created. The copy
# is the team's own from then on, so a Task Force changed later changes nothing
# here. Ships in drydock stay behind; an event team also keeps which ship each
# spot is, so the op knows whose ship it fields.
module BuiltFromTaskForce
  extend ActiveSupport::Concern

  included do
    belongs_to :source_task_force, class_name: "FleetTaskForce", optional: true

    # Whoever builds the team: they know their own ship is going.
    attr_accessor :fielded_by

    attr_readonly :source_task_force_id

    validate :source_task_force_belongs_to_the_fleet, on: :create
    validate :one_source_only, on: :create

    before_validation :take_over_task_force_details, on: :create
    after_create :copy_source_task_force, unless: -> { try(:duplicated) }
  end

  private def take_over_task_force_details
    return if source_task_force.blank?

    self.title = source_task_force.name if title.blank?
    self.description = source_task_force.short_description.presence if description.blank?
  end

  private def copy_source_task_force
    return if source_task_force.blank?

    source_task_force.sync_lineup! if source_task_force.lineup_stale?
    team = MissionTeams::Copier.preload(MissionTeam.where(id: source_task_force.team.id)).first
    @task_force_copier = MissionTeams::Copier.new(team, self, skip_ship: ->(ship) { !source_task_force.fieldable_vehicle?(ship.vehicle) })
    @task_force_copier.copy!
  end

  private def copied_task_force_slots
    @task_force_copier&.copied_slots || []
  end

  private def source_task_force_belongs_to_the_fleet
    return if source_task_force_id.blank?
    return errors.add(:source_task_force, :not_in_fleet) if source_task_force.blank?

    fleet_id = squadron_fleet_id
    return if fleet_id.blank? || source_task_force.fleet_id == fleet_id

    errors.add(:source_task_force, :not_in_fleet)
  end

  private def one_source_only
    return if source_task_force_id.blank? || source_flight_id.blank?

    errors.add(:source_task_force, :one_source)
  end
end
