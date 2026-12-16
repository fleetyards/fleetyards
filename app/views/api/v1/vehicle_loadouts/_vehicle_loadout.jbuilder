# frozen_string_literal: true

json.cache! ["v6", vehicle_loadout, Manufacturer.artwork_version] do
  json.partial!("api/v1/vehicle_loadouts/base", vehicle_loadout:)
end

# Whether the ship it is read through flies it; read on its own, whether any of
# the owner's ships does.
json.active local_assigns[:vehicle] ? vehicle.active_loadout_id == vehicle_loadout.id : vehicle_loadout.flying_vehicles.any?
