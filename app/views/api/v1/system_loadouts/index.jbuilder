# frozen_string_literal: true

json.array! @system_loadouts do |vehicle_loadout|
  json.partial!("api/v1/vehicle_loadouts/vehicle_loadout", vehicle_loadout:)

  json.contracts @contracts[vehicle_loadout.id] do |mission|
    json.slug mission.slug
    json.name GameMission.plain_text(mission.name, mission.placeholder_values)
  end
end
