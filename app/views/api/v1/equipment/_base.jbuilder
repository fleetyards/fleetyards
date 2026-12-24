# frozen_string_literal: true

json.id equipment.id
json.name equipment.name
json.slug equipment.slug
json.sc_ref equipment.sc_ref
json.description equipment.description

json.equipment_type equipment.equipment_type
json.equipment_type_label equipment.equipment_type_label
json.item_type equipment.item_type
json.item_type_label equipment.item_type_label
json.sub_type equipment.sub_type
json.sub_type_label equipment.sub_type_label
json.weapon_class equipment.weapon_class
json.weapon_class_label equipment.weapon_class_label

json.slot equipment.slot
json.slot_label equipment.slot_label
json.size equipment.size
json.grade equipment.grade
json.rate_of_fire equipment.rate_of_fire&.to_f
json.range equipment.range&.to_f
json.storage equipment.storage&.to_f
json.alpha_damage equipment.alpha_damage&.to_f
json.dps equipment.dps&.to_f

json.volume equipment.volume&.to_f
json.volume_dimensions equipment.volume_dimensions
json.fit equipment.fit
json.inventory equipment.inventory
json.head_wear equipment.head_wear

json.damage_reduction equipment.damage_reduction&.to_f
json.temperature_rating equipment.temperature_rating
json.radiation_protection equipment.radiation_protection&.to_f
json.radiation_scrub_rate equipment.radiation_scrub_rate&.to_f
json.g_force_tolerance equipment.g_force_tolerance&.to_f
json.core_compatibility equipment.core_compatibility
json.core_compatibility_label equipment.core_compatibility_label
json.backpack_compatibility equipment.backpack_compatibility
json.backpack_compatibility_label equipment.backpack_compatibility_label

if equipment.manufacturer.present?
  json.manufacturer do
    json.partial! "api/v1/manufacturers/base", manufacturer: equipment.manufacturer
  end
end

json.availability do
  json.bought_at do
    json.array! equipment.bought_at, partial: "api/v1/item_prices/base", as: :item_price
  end
  json.sold_at do
    json.array! equipment.sold_at, partial: "api/v1/item_prices/base", as: :item_price
  end
end

json.retired equipment.retired?

json.store_image do
  json.partial! "api/v1/shared/file", record: equipment, attr: equipment.display_image_attr || :store_image
end

# The top-level `store_image` above predates `media`, so a list leaves it out
# of `media` rather than render the same file twice.
extended = local_assigns.fetch(:extended, false)
json.media do
  json.partial! "api/v1/shared/item_media", record: equipment, extended:, fallback: true, views: %i[angled_view], store_image: extended
end

json.attach_points equipment.attach_points if extended
json.stats equipment.stats if extended

json.partial! "api/shared/dates", record: equipment
