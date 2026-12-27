# frozen_string_literal: true

json.array! @lots do |lot|
  json.component_id lot.component_id
  json.quantity lot.quantity

  if lot.inventory
    json.inventory do
      json.name lot.inventory.name
      json.slug lot.inventory.slug
      json.vehicle_name lot.inventory.vehicle.display_name if lot.inventory.vehicle
    end
  end

  if lot.crafted?
    json.crafted do
      json.blueprint_id lot.blueprint.id
      json.blueprint_slug lot.blueprint.slug
      json.qualities lot.crafted_qualities.sort_by { |position, _| position.to_i } do |position, quality|
        json.position position.to_i
        json.quality quality
      end
    end
  end
end
