# frozen_string_literal: true

if vehicle.present?
  json.vehicle do
    json.id vehicle.id
    json.name(vehicle.name_visible? ? vehicle.name : nil)
    json.username(vehicle.user.hide_owner? ? nil : vehicle.user.username)
  end
else
  json.vehicle nil
end
