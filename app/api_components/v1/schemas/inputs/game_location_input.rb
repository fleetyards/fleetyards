# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      # A place with the levels above it, ordered from the system down.
      class GameLocationInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            id: {type: [:string, :null], maxLength: 255},
            displayName: {type: [:string, :null], maxLength: 255},
            hierarchy: {type: :array, items: GameLocationNodeInput, maxItems: 20},
            jurisdiction: GameLocationNodeInput,
            armisticeZone: {type: [:boolean, :null]}
          },
          additionalProperties: false
        })
      end
    end
  end
end
