# frozen_string_literal: true

json.cache! ["v2", model_snub_craft, model_snub_craft.model_module] do
  json.partial!("admin/api/v1/model_snub_crafts/base", model_snub_craft:)
end
