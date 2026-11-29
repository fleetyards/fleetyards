# frozen_string_literal: true

# Rendered in one pass: an export runs to thousands of rows, and a partial per
# row would dominate the render time.
hangar_link = local_assigns.fetch(:hangar_link, false)

# A member's avatar is the same signed URL on every ship they own, and signing
# it is the costliest field here.
avatar_urls = Hash.new do |urls, user|
  urls[user] = user.shown_avatar.attached? ? rails_representation_url(user.shown_avatar.representation(ActiveStorageVariants::REPRESENTATION_SIZES[:small])) : nil
end

json.array! vehicles do |vehicle|
  json.name vehicle.export_name
  json.slug hangar_link ? vehicle.model.hangar_link_slug : vehicle.model.slug
  json.ship_code vehicle.model.sc_data_identifier
  json.manufacturer_name vehicle.model.manufacturer.name
  json.manufacturer_code vehicle.model.manufacturer.code
  json.paint_slugs vehicle.model_paints.map(&:slug)
  # Shown to the fleet only where the owner shows them, as in the fleet list.
  json.ship_name(vehicle.name_visible? ? vehicle.name : nil)
  json.ship_serial(vehicle.name_visible? ? vehicle.serial : nil)
  json.wanted vehicle.wanted
  json.flagship vehicle.flagship
  json.public vehicle.public
  json.name_visible vehicle.name_visible
  json.sale_notify vehicle.sale_notify
  json.groups vehicle.hangar_groups.map(&:name)
  json.modules vehicle.model_modules.map(&:name)
  json.upgrades vehicle.model_upgrades.map(&:name)
  if vehicle.user.hide_owner?
    json.username nil
    json.user_avatar nil
    json.user_rsi_handle nil
  else
    json.username vehicle.user.username
    json.user_avatar avatar_urls[vehicle.user]
    json.user_rsi_handle vehicle.user.rsi_handle
  end
end
