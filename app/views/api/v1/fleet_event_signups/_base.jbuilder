# frozen_string_literal: true

json.id fleet_event_signup.id
json.fleet_event_id fleet_event_signup.fleet_event_id
json.fleet_event_slot_id fleet_event_signup.fleet_event_slot_id
json.occurrence_date fleet_event_signup.occurrence_date
json.status fleet_event_signup.status
json.notes fleet_event_signup.notes
json.confirmed_at fleet_event_signup.confirmed_at
json.withdrawn_at fleet_event_signup.withdrawn_at

if fleet_event_signup.user.present?
  json.user do
    json.id fleet_event_signup.user.id
    json.username fleet_event_signup.user.username
  end
else
  json.user nil
end

if fleet_event_signup.vehicle.present?
  json.vehicle do
    json.id fleet_event_signup.vehicle.id
    json.name fleet_event_signup.vehicle.name
    if fleet_event_signup.vehicle.model.present?
      json.model do
        json.id fleet_event_signup.vehicle.model.id
        json.name fleet_event_signup.vehicle.model.name
        json.slug fleet_event_signup.vehicle.model.slug
        json.classification fleet_event_signup.vehicle.model.classification
        json.foci fleet_event_signup.vehicle.model.foci
        json.size fleet_event_signup.vehicle.model.size
        json.crew fleet_event_signup.vehicle.model.crew
        json.cargo fleet_event_signup.vehicle.model.cargo
        json.partial! "api/v1/shared/ship_model_image", model: fleet_event_signup.vehicle.model
        json.angled_view do
          json.partial! "api/v1/shared/file", record: fleet_event_signup.vehicle.model, attr: :angled_view_colored
        end
        # Resolved once per render: answering which build is served takes
        # several queries, and this partial renders once per signup.
        @positions_build ||= ScData::Source.current.served_for(HardpointBuild)
        json.position_count fleet_event_signup.vehicle.model.model_positions.in_build(@positions_build).count
      end
    else
      json.model nil
    end
    # Everyone on the event reads this, so only a loadout its owner shares.
    active_loadout = fleet_event_signup.vehicle.active_loadout
    active_loadout = nil unless active_loadout&.public?
    json.active_loadout do
      json.partial! "api/v1/vehicle_loadouts/base", vehicle_loadout: active_loadout, vehicle: fleet_event_signup.vehicle if active_loadout.present?
    end
  end
else
  json.vehicle nil
end
