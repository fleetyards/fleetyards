# frozen_string_literal: true

module V1
  module Schemas
    module Beacons
      # A place as the game names it.
      class BeaconPlace
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            id: {type: :string},
            displayName: {type: [:string, :null]},
            hierarchy: {type: :array, items: BeaconPlaceStep, description: "The path from the system, this place last"}
          },
          additionalProperties: false,
          required: %w[id]
        })
      end
    end
  end
end
