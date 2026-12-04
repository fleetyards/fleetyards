# frozen_string_literal: true

json.ships @vehicles do |vehicle|
  json.vehicle_id vehicle.id
  json.name vehicle.name
  json.model_name vehicle.model&.name
  json.model_slug vehicle.model&.slug
  view = %i[angled_view_colored angled_view].find { |attr| vehicle.model&.public_send(attr)&.attached? }
  if view
    json.angled_view do
      json.partial! "api/v1/shared/file", record: vehicle.model, attr: view
    end
  else
    json.angled_view nil
  end
  json.location_synced_at vehicle.location_synced_at
  json.location do
    json.partial! "api/v1/locations/link", location: vehicle.linked_location
  end
  json.path @paths[vehicle.location_id]
end

last_location = @game_state&.last_location
if last_location
  json.last_seen do
    json.location do
      json.partial! "api/v1/locations/link", location: last_location
    end
    json.path @paths[last_location.id]
    json.at @game_state.last_location_at
  end
else
  json.last_seen nil
end
