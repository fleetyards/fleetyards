# frozen_string_literal: true

extended = local_assigns.fetch(:extended, false)

json.cache! ["v7", model_paint, extended] do
  json.partial!("api/v1/model_paints/base", model_paint:, extended:)
end
