# frozen_string_literal: true

json.cache! ["v6", vehicle_loadout, Manufacturer.artwork_version] do
  json.partial!("api/v1/vehicle_loadouts/base", vehicle_loadout:)
end

json.active vehicle.active_loadout_id == vehicle_loadout.id if local_assigns[:vehicle]
