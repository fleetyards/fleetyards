# frozen_string_literal: true

json.id model_paint.id
json.name model_paint.name
json.slug model_paint.slug
if model_paint.store_image.attached?
  json.store_image do
    json.partial! "api/v1/shared/file", record: model_paint, attr: :store_image
  end
end
