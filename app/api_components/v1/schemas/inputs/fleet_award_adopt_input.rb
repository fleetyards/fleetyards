# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      class FleetAwardAdoptInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            keys: {type: :array, minItems: 1, items: {type: :string}, description: "Catalogue keys of awards or rank tracks"}
          },
          required: %w[keys],
          additionalProperties: false
        })
      end
    end
  end
end
