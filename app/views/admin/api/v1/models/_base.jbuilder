# frozen_string_literal: true

json.id model.id
json.sc_identifier model.sc_data_identifier
json.sc_key model.sc_key
json.in_game model.in_game?
json.name model.name
json.slug model.slug
json.hidden model.hidden
json.keep_cargo model.keep_cargo
json.active model.active
json.positions_need_curation model.positions_need_curation

json.base_model_id model.base_model_id

json.availability do
  json.bought_at do
    json.array! model.bought_at, partial: "api/v1/item_prices/base", as: :item_price
  end
  json.rental_at do
    json.array! model.rental_at, partial: "api/v1/item_prices/base", as: :item_price
  end
  json.sold_at do
    json.array! model.sold_at, partial: "api/v1/item_prices/base", as: :item_price
  end
end

json.classification model.classification
json.classification_label Model.classification_label(model.classification)

json.adi_map model.adi_map

json.crew({})
json.crew do
  json.value model.crew
  json.label model.crew.to_s
end

json.description model.description
json.erkul_identifier model.erkul_identifier
json.foci model.foci
json.foci_labels model.foci_labels
json.stealth model.stealth
json.rsi_focus model.rsi_focus
json.sc_role model.sc_role
json.ccu_override model.ccu_override
json.ccu_on_sale model.ccu_on_sale
json.ccu_source_seen_at model.ccu_source_seen_at&.utc&.iso8601
json.ccu_target_seen_at model.ccu_target_seen_at&.utc&.iso8601
json.has_images model.images_count.positive?
json.has_modules model.module_hardpoints_count.positive?
json.has_paints model.model_paints_count.positive?
json.has_upgrades model.upgrade_kits_count.positive?
json.has_videos model.videos_count.positive?
json.holo(model.holo.attached? ? rails_blob_url(model.holo) : nil)
json.last_updated_at model.last_updated_at&.utc&.iso8601
json.last_updated_at_label((I18n.l(model.last_updated_at.utc, format: :label) if model.last_updated_at.present?))

json.links do
  json.store_url model.store_url
  json.sales_page_url model.sales_page_url
end

json.loaners do
  json.array! model.loaners, partial: "api/v1/models/loaner", as: :loaner
end

json.manufacturer do
  json.partial! "admin/api/v1/manufacturers/base", manufacturer: model.manufacturer
end

json.media({})
json.media do
  json.angled_view do
    json.partial! "api/v1/shared/file", record: model, attr: :angled_view
  end
  json.angled_view_colored do
    json.partial! "api/v1/shared/file", record: model, attr: :angled_view_colored
  end
  json.fleetchart_image(model.fleetchart_image.attached? ? rails_blob_url(model.fleetchart_image) : nil)
  json.extended_holo do
    json.partial! "api/v1/shared/file", record: model, attr: :extended_holo
  end
  json.extended_top_view do
    json.partial! "api/v1/shared/file", record: model, attr: :extended_top_view
  end
  json.extended_top_view_colored do
    json.partial! "api/v1/shared/file", record: model, attr: :extended_top_view_colored
  end
  json.extended_port_view do
    json.partial! "api/v1/shared/file", record: model, attr: :extended_port_view
  end
  json.extended_port_view_colored do
    json.partial! "api/v1/shared/file", record: model, attr: :extended_port_view_colored
  end
  json.extended_front_view do
    json.partial! "api/v1/shared/file", record: model, attr: :extended_front_view
  end
  json.extended_front_view_colored do
    json.partial! "api/v1/shared/file", record: model, attr: :extended_front_view_colored
  end
  json.extended_angled_view do
    json.partial! "api/v1/shared/file", record: model, attr: :extended_angled_view
  end
  json.extended_angled_view_colored do
    json.partial! "api/v1/shared/file", record: model, attr: :extended_angled_view_colored
  end

  json.landed_holo do
    json.partial! "api/v1/shared/file", record: model, attr: :landed_holo
  end

  json.landed_top_view do
    json.partial! "api/v1/shared/file", record: model, attr: :landed_top_view
  end

  json.landed_top_view_colored do
    json.partial! "api/v1/shared/file", record: model, attr: :landed_top_view_colored
  end

  json.landed_port_view do
    json.partial! "api/v1/shared/file", record: model, attr: :landed_port_view
  end

  json.landed_port_view_colored do
    json.partial! "api/v1/shared/file", record: model, attr: :landed_port_view_colored
  end

  json.landed_front_view do
    json.partial! "api/v1/shared/file", record: model, attr: :landed_front_view
  end

  json.landed_front_view_colored do
    json.partial! "api/v1/shared/file", record: model, attr: :landed_front_view_colored
  end

  json.landed_angled_view do
    json.partial! "api/v1/shared/file", record: model, attr: :landed_angled_view
  end

  json.landed_angled_view_colored do
    json.partial! "api/v1/shared/file", record: model, attr: :landed_angled_view_colored
  end
  json.front_view do
    json.partial! "api/v1/shared/file", record: model, attr: :front_view
  end
  json.front_view_colored do
    json.partial! "api/v1/shared/file", record: model, attr: :front_view_colored
  end
  json.port_view do
    json.partial! "api/v1/shared/file", record: model, attr: :port_view
  end
  json.port_view_colored do
    json.partial! "api/v1/shared/file", record: model, attr: :port_view_colored
  end
  json.store_image do
    json.partial! "api/v1/shared/file", record: model, attr: :store_image
  end
  json.rsi_store_image do
    json.partial! "api/v1/shared/file", record: model, attr: :rsi_store_image
  end
  json.top_view do
    json.partial! "api/v1/shared/file", record: model, attr: :top_view
  end
  json.top_view_colored do
    json.partial! "api/v1/shared/file", record: model, attr: :top_view_colored
  end
  json.holo do
    json.partial! "api/v1/shared/file", record: model, attr: :holo
  end
  json.brochure do
    json.partial! "api/v1/shared/file", record: model, attr: :brochure
  end

  Model::LITE_HOLO_ATTACHMENT_NAMES.each do |name|
    json.set! name do
      json.partial! "api/v1/shared/file", record: model, attr: name
    end
  end

  if local_assigns.fetch(:extended, false)
    (Model::DETAIL_ATTACHMENT_NAMES + Model::LOADOUT_PREVIEW_ATTACHMENT_NAMES).each do |name|
      json.set! name do
        json.partial! "api/v1/shared/file", record: model, attr: name
      end
    end
  end
end

json.metrics({})
json.metrics do
  json.beam model.beam.to_f
  json.beam_label model.beam_label
  json.cargo model.cargo.to_f
  json.cargo_label model.cargo_label
  json.personal_inventory model.personal_inventory.to_f
  json.personal_inventory_label model.personal_inventory_label
  json.beds model.beds
  json.fleetchart_offset_length (model.fleetchart_offset_length || model.length).to_f
  json.fleetchart_offset_beam (model.fleetchart_offset_beam || model.beam).to_f
  json.extended_length model.extended_length&.to_f
  json.extended_length_label model.extended_length_label
  json.extended_beam model.extended_beam&.to_f
  json.extended_beam_label model.extended_beam_label
  json.extended_height model.extended_height&.to_f
  json.extended_height_label model.extended_height_label
  json.landed_length model.landed_length&.to_f
  json.landed_length_label model.landed_length_label
  json.landed_beam model.landed_beam&.to_f
  json.landed_beam_label model.landed_beam_label
  json.landed_height model.landed_height&.to_f
  json.landed_height_label model.landed_height_label
  json.extended_fleetchart_offset_length model.extended_fleetchart_offset_length&.to_f
  json.extended_fleetchart_offset_beam model.extended_fleetchart_offset_beam&.to_f
  json.landed_fleetchart_offset_length model.landed_fleetchart_offset_length&.to_f
  json.landed_fleetchart_offset_beam model.landed_fleetchart_offset_beam&.to_f
  json.height model.height.to_f
  json.height_label model.height_label
  json.hydrogen_fuel_tank_size model.hydrogen_fuel_tank_size&.to_f
  json.is_ground_vehicle model.ground
  json.length model.length.to_f
  json.length_label model.length_label
  json.mass model.mass.to_f
  json.mass_label model.mass.to_f.to_s
  json.quantum_fuel_tank_size model.quantum_fuel_tank_size&.to_f
  json.size model.size
  json.size_label Model.size_label(model.size)
  json.dock_size model.dock_size
  json.vehicle_size model.vehicle_size
end

json.cargo_holds model.cargo_holds
json.hydrogen_fuel_tanks model.hydrogen_fuel_tanks
json.quantum_fuel_tanks model.quantum_fuel_tanks
json.external_fuel_tanks model.external_fuel_tanks
json.storage_containers model.storage_containers || []
json.weapon_racks model.weapon_racks || []
json.lockers model.lockers
json.refuel_boom model.refuel_boom
json.landing_services model.landing_services || []
json.servicing_areas(model.servicing_areas || []) do |area|
  json.key area["key"]
  json.name model.servicing_area_names[area["key"]].presence
  json.width area["width"].to_f
  json.length area["length"].to_f
  json.height area["height"].to_f
end

json.on_sale model.on_sale
json.player_ownable model.player_ownable
json.ingame_only model.ingame_only
json.can_land_on_planets model.can_land_on_planets
json.pledge_price((model.pledge_price.to_f if model.pledge_price.present?))
json.pledge_price_label model.pledge_price_label
json.price((model.price.to_f if model.price.present?))
json.price_label model.price_label
json.production_note model.production_note
json.production_status model.production_status
json.rsi_id model.rsi_id
json.rsi_name model.rsi_name
json.rsi_slug model.rsi_slug
json.sc_length model.sc_length&.to_f
json.sc_beam model.sc_beam&.to_f
json.sc_height model.sc_height&.to_f
json.dimensions_measured_at model.dimensions_measured_at
json.holo_to_scale model.holo.attached? && model.dimensions_measured_at.present?

json.speeds({})
json.speeds do
  json.ground_acceleration model.ground_acceleration&.to_f
  json.ground_deceleration model.ground_deceleration&.to_f
  json.ground_max_speed model.ground_max_speed&.to_f
  json.ground_reverse_speed model.ground_reverse_speed&.to_f
  json.max_speed model.max_speed&.to_f
  json.pitch model.pitch&.to_f
  json.pitch_boosted model.pitch_boosted&.to_f
  json.roll model.roll&.to_f
  json.roll_boosted model.roll_boosted&.to_f
  json.scm_speed model.scm_speed&.to_f
  json.scm_speed_boosted model.scm_speed_boosted&.to_f
  json.yaw model.yaw&.to_f
  json.yaw_boosted model.yaw_boosted&.to_f
end

if local_assigns.fetch(:extended, false)
  json.dock_counts do
    json.array! model.dock_counts, partial: "api/v1/dock_counts/base", as: :dock_count
  end
  json.partial! "api/shared/links", record: model
end

json.partial! "api/shared/dates", record: model
