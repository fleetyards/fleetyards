# frozen_string_literal: true

json.hull_radius @hull_radius
json.salvagers @salvagers do |salvager|
  reach = salvager.reach(@hull_radius)
  model = salvager.model

  json.slug model.slug
  json.name model.name
  json.max_radius salvager.max_radius
  json.action reach.action
  json.seconds reach.seconds

  if model.display_image_attr
    json.store_image do
      json.partial! "api/v1/shared/file", record: model, attr: model.display_image_attr
    end
  end
end
