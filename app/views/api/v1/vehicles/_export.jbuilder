# frozen_string_literal: true

json.name vehicle.export_name
json.slug local_assigns[:hangar_link] ? vehicle.model.hangar_link_slug : vehicle.model.slug
json.ship_code vehicle.model.sc_data_identifier
json.manufacturer_name vehicle.model.manufacturer.name
json.manufacturer_code vehicle.model.manufacturer.code
json.paint_slugs vehicle.model_paints.map(&:slug)
json.ship_name vehicle.name
json.ship_serial vehicle.serial
json.wanted vehicle.wanted
json.bought_via vehicle.bought_via
json.flagship vehicle.flagship
json.public vehicle.public
json.name_visible vehicle.name_visible
json.sale_notify vehicle.sale_notify
json.groups vehicle.hangar_groups.map(&:name)
json.modules vehicle.model_modules.map(&:name)
json.upgrades vehicle.model_upgrades.map(&:name)
if (swaps = vehicle.snub_craft_swap_names)
  json.snub_craft_swaps swaps.map { |replaces, with| {replaces:, with:} }
end
