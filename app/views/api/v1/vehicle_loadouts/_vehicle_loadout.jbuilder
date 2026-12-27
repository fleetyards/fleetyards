# frozen_string_literal: true

json.cache! ["v9", vehicle_loadout, vehicle_loadout.model_paint, Manufacturer.artwork_version] do
  json.partial!("api/v1/vehicle_loadouts/base", vehicle_loadout:)
  json.listed vehicle_loadout.listed
end

# Whether the ship it is read through flies it; read on its own, whether any of
# the owner's ships does.
json.active vehicle_loadout.flown?(local_assigns[:vehicle])
