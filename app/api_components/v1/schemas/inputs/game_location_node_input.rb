# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      # One level of a place as the game names it.
      class GameLocationNodeInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            id: {type: [:string, :null], maxLength: 255},
            displayName: {type: [:string, :null], maxLength: 255}
          },
          additionalProperties: false
        })
      end
    end
  end
end
