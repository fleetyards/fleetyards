# frozen_string_literal: true

component_key = Component.touched_cache_key

json.items do
  json.array! HardpointTree.attach(@model_modules.to_a) do |model_module|
    # Prices too, the module's and its hardpoints' components': a price sync
    # touches neither the module nor its slots. The components themselves, whose
    # pictures change without touching either. The locale, because the
    # hardpoints' components carry translated labels.
    json.cache! [
      "v8", I18n.locale, model_module, ::ScData::Source.current, ItemPrice.cache_key_for("Component", "ModelModule"), component_key, Manufacturer.artwork_version
    ] do
      json.partial!("api/v1/model_modules/base", model_module:)
    end
    json.slot @module_slots[model_module.id]
    json.stock @stock_module_ids.include?(model_module.id)
    part = @module_parts[model_module.sc_key&.downcase]
    json.holo_url part&.holo&.attached? ? rails_blob_url(part.holo) : nil
    json.holo_textured_url rails_blob_url(part.holo_textured) if part&.holo_textured&.attached?
    # Drawn where the module has no store image of its own.
    if part&.angled_view&.attached?
      json.angled_view do
        json.partial! "api/v1/shared/file", record: part, attr: :angled_view
      end
    end
  end
end
# Outside the cached items: which parts a recipe makes follows the build being
# served, not the module rows.
json.craftable_component_ids @craftable_module_component_ids.to_a
json.partial! "api/shared/meta", result: @model_modules
