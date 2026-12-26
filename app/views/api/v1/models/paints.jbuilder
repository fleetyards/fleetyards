# frozen_string_literal: true

json.array! @paints do |model_paint|
  json.partial! "api/v1/model_paints/model_paint", model_paint:, extended: true
end
