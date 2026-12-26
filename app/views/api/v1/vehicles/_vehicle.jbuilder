# frozen_string_literal: true

json.cache! ["v26", vehicle.model, vehicle.model&.facts, vehicle.model&.stock_loadout_stat, ::ScData::Source.current, Manufacturer.artwork_version, vehicle, vehicle.fitted_loadout_stat, vehicle.active_loadout&.model_paint, vehicle.linked_location&.link_cache_key, vehicle.launch_port_location&.link_cache_key, vehicle.model&.manufacturer, (vehicle.effective_plaque_style if vehicle.dedication.present?), I18n.locale] do
  json.partial!("api/v1/vehicles/base", vehicle:)
end
