# frozen_string_literal: true

json.id fleet_task_force.id
json.name fleet_task_force.name
json.slug fleet_task_force.slug
json.short_description fleet_task_force.short_description
json.description fleet_task_force.description
json.partial! "api/v1/locations/linked", key: :home_location, location: fleet_task_force.home_location
json.partial! "api/v1/locations/linked", key: :home_system, location: fleet_task_force.home_system
json.partial! "api/v1/locations/linked", key: :home_body, location: fleet_task_force.home_body
json.vehicles do
  json.array! fleet_task_force.fleet_task_force_vehicles.sort_by { |entry| [entry.accepted? ? 0 : 1, entry.created_at] },
    partial: "api/v1/fleet_task_force_vehicles/fleet_task_force_vehicle", as: :fleet_task_force_vehicle,
    locals: {last_fielded_at: local_assigns[:last_fielded_at]}
end

if local_assigns[:lineup]
  team = fleet_task_force.team

  json.team_id team.id

  json.slots do
    json.array! team.mission_slots,
      partial: "api/v1/mission_slots/mission_slot",
      as: :mission_slot
  end

  json.ships do
    json.array! team.mission_ships,
      partial: "api/v1/mission_ships/mission_ship",
      as: :mission_ship
  end

  json.deployments do
    json.array! deployments, partial: "api/v1/fleet_task_forces/deployment", as: :fleet_event
  end
end

json.partial! "api/shared/dates", record: fleet_task_force
