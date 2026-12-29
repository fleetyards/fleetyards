# frozen_string_literal: true

module V1
  module Schemas
    module Beacons
      class BeaconPlaceStep
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            id: {type: :string},
            displayName: {type: [:string, :null]}
          },
          additionalProperties: false,
          required: %w[id]
        })
      end
    end
  end
end
