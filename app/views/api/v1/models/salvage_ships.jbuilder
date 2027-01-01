# frozen_string_literal: true

json.salvagers @salvagers do |salvager|
  model = salvager.model

  json.slug model.slug
  json.name model.name
  json.disintegration_max_radius salvager.disintegration&.dig("max_radius")
  json.fracture_max_radius salvager.fracture&.dig("max_radius")
  json.materials @materials[model.id] do |material|
    sold = material.sold

    json.source material.source
    json.slug material.commodity.slug
    json.name material.commodity.name
    json.sold_slug sold.slug
    json.sold_name sold.name
    json.price sold.buy_price&.to_f
  end

  if model.display_image_attr
    json.store_image do
      json.partial! "api/v1/shared/file", record: model, attr: model.display_image_attr
    end
  end
end
