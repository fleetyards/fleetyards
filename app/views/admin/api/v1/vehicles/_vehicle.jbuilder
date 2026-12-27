# frozen_string_literal: true

json.cache! ["v12", vehicle.model, vehicle.model&.facts, Manufacturer.artwork_version, vehicle, vehicle.active_loadout&.model_paint] do
  json.partial!("admin/api/v1/vehicles/base", vehicle:)
end
