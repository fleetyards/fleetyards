# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      class SavedFilterCreateInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            path: {type: :string},
            name: {type: :string},
            query: {type: :string}
          },
          required: %w[path name query],
          additionalProperties: false
        })
      end
    end
  end
end
