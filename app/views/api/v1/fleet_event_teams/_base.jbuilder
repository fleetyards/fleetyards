# frozen_string_literal: true

occurrence_date = local_assigns[:occurrence_date]

json.id fleet_event_team.id
json.fleet_event_id fleet_event_team.fleet_event_id
json.title fleet_event_team.title
json.description fleet_event_team.description
json.position fleet_event_team.position

if fleet_event_team.fleet_squadron
  json.fleet_squadron do
    json.partial! "api/v1/fleet_squadrons/ref", fleet_squadron: fleet_event_team.fleet_squadron
  end
else
  json.fleet_squadron nil
end

json.source_task_force_id fleet_event_team.source_task_force_id

json.slots do
  json.array! fleet_event_team.fleet_event_slots,
    partial: "api/v1/fleet_event_slots/fleet_event_slot",
    as: :fleet_event_slot,
    locals: {occurrence_date: occurrence_date}
end

json.ships do
  json.array! fleet_event_team.fleet_event_ships,
    partial: "api/v1/fleet_event_ships/fleet_event_ship",
    as: :fleet_event_ship,
    locals: {occurrence_date: occurrence_date}
end
