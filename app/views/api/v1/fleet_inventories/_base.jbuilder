# frozen_string_literal: true

json.id fleet_inventory.id
json.name fleet_inventory.name
json.slug fleet_inventory.slug
json.description fleet_inventory.description
json.visibility fleet_inventory.visibility
json.location fleet_inventory.location
json.partial! "api/v1/locations/linked", key: :linked_location, location: fleet_inventory.linked_location
json.entries_count fleet_inventory.fleet_inventory_items.size

stock = fleet_inventory.current_stock
json.total_scu stock.select { |s| s.unit == "scu" }.sum(&:net_quantity).to_f
json.total_units stock.select { |s| s.unit == "units" }.sum(&:net_quantity).to_f

if fleet_inventory.manager.present?
  json.manager do
    json.id fleet_inventory.manager.id
    json.username fleet_inventory.manager.username
    json.rsi_handle fleet_inventory.manager.rsi_handle
    json.discord_profile_url fleet_inventory.manager.discord_profile_url
    json.citizenid_profile_url fleet_inventory.manager.citizenid_profile_url
  end
else
  json.manager nil
end

# The picture somebody picked for this hold. Held next to the attachment rather
# than resolved here: the app it is drawn in is the one that ships the art.
json.image_preset fleet_inventory.image_preset

json.capacity_scu fleet_inventory.capacity_scu
json.dimensions fleet_inventory.dimensions

if fleet_inventory.image.attached?
  json.image do
    json.partial! "api/v1/shared/file", record: fleet_inventory, attr: :image
  end
else
  json.image nil
end

json.partial! "api/shared/dates", record: fleet_inventory

# The squadrons this is held to, if any. The same ref the roster badges with,
# so a list can draw the emblem without a second request.
json.fleet_squadrons do
  json.array! fleet_inventory.fleet_squadrons.sort_by { |squadron| [squadron.team? ? 1 : 0, squadron.rank] } do |squadron|
    json.id squadron.id
    json.name squadron.name
    json.slug squadron.slug
    json.color squadron.color
    json.team squadron.team

    if squadron.icon.attached?
      json.icon do
        json.partial! "api/v1/shared/file", record: squadron, attr: :icon
      end
    else
      json.icon nil
    end
  end
end
