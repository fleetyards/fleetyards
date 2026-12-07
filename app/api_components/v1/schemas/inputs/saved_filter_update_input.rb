# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      class SavedFilterUpdateInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            name: {type: :string},
            query: {type: :string}
          },
          additionalProperties: false
        })
      end
    end
  end
end
