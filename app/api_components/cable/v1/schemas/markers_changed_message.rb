# frozen_string_literal: true

module Cable
  module V1
    module Schemas
      # A marker the reader may see came, changed or went. Clients load the
      # markers again.
      class MarkersChangedMessage
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {type: {type: :string, enum: %w[changed]}},
          additionalProperties: false,
          required: %w[type]
        })
      end
    end
  end
end
