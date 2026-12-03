# frozen_string_literal: true

json.id fleet_task_force_vehicle.id
json.status fleet_task_force_vehicle.status
json.readiness fleet_task_force_vehicle.readiness
json.vehicle do
  json.partial! "api/v1/fleet_squadron_vehicles/fleet_squadron_vehicle", vehicle: fleet_task_force_vehicle.vehicle
end
owner = fleet_task_force_vehicle.owner
json.owner do
  json.id owner.id
  json.username owner.username
  if owner.shown_avatar.attached?
    json.avatar do
      json.partial! "api/v1/shared/file", record: owner, attr: :shown_avatar
    end
  end
end
json.requested_by_username fleet_task_force_vehicle.requested_by&.user&.username
json.accepted_at fleet_task_force_vehicle.accepted_at&.utc&.iso8601
json.last_fielded_at local_assigns[:last_fielded_at]&.dig(fleet_task_force_vehicle.vehicle_id)&.utc&.iso8601
json.partial! "api/shared/dates", record: fleet_task_force_vehicle
