# frozen_string_literal: true

module FleetTaskForces
  # When the fleet's ships last went out on an op, so officers can rotate them
  # and let some rest or be repaired. A ship counts as fielded by an event
  # that is not a draft and was not called off, once it has started.
  class Fielding
    FIELDED_STATUSES = %w[open locked active completed].freeze

    DEPLOYMENTS_LIMIT = 10

    def self.fielded_events(fleet)
      fleet.fleet_events.where(status: FIELDED_STATUSES)
    end

    # vehicle id => the start of the last op that fielded it.
    def self.last_fielded_at(fleet, vehicle_ids)
      return {} if vehicle_ids.blank?

      FleetEventShip.unscoped
        .joins(fleet_event_team: :fleet_event)
        .merge(fielded_events(fleet).where(starts_at: ..Time.current))
        .where(vehicle_id: vehicle_ids)
        .group(:vehicle_id)
        .maximum("fleet_events.starts_at")
    end

    # The ops a Task Force was built into, the next ones included, latest first.
    def self.deployments(task_force, scope)
      scope
        .merge(fielded_events(task_force.fleet))
        .where(id: FleetEventTeam.where(source_task_force_id: task_force.id).select(:fleet_event_id))
        .order(starts_at: :desc)
        .limit(DEPLOYMENTS_LIMIT)
    end
  end
end
