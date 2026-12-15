# frozen_string_literal: true

json.array! @components do |component|
  json.sc_key component.sc_key.downcase
  json.ports(component.hardpoint_transforms&.fetch("ports", nil) || []) do |port|
    json.partial! "api/v1/models/loadout_preview/port", port:, built_in_items: {}
  end
end
