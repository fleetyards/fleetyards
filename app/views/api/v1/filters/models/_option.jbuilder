# frozen_string_literal: true

json.cache! ["v4/filters/models/option", model] do
  json.id model.id
  json.name model.name
  json.slug model.slug

  json.manufacturer do
    json.name model.manufacturer&.name
    json.slug model.manufacturer&.slug
    json.code model.manufacturer&.code
  end

  json.classification model.classification
  json.classification_label Model.classification_label(model.classification)

  json.media do
    json.store_image do
      json.partial! "api/v1/shared/file", record: model, attr: model.display_image_attr || :store_image
    end
    json.angled_view do
      json.partial! "api/v1/shared/file", record: model, attr: :angled_view
    end
    json.angled_view_colored do
      json.partial! "api/v1/shared/file", record: model, attr: :angled_view_colored
    end
  end
end

# Outside the fragment cache: both depend on who is asking, the cache key does not.
json.in_hangar owned_model_ids.include?(model.id)
json.on_wishlist wanted_model_ids.include?(model.id)
