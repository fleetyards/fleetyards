# frozen_string_literal: true

module V1
  module Schemas
    module Beacons
      # What the game's /showlocation gave.
      class BeaconPosition
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            system: {type: :string, description: "stanton, pyro or nyx"},
            body: {type: [:string, :null], description: "The planet or moon it stands on, which turns; null in space"},
            at: {type: :string, format: "date-time", description: "When the caller stood there"},
            gameTime: {type: [:integer, :null], minimum: 0, description: "The game's own clock at that moment, in milliseconds"},
            pos: {type: :array, items: {type: :number}, minItems: 3, maxItems: 3, description: "Metres in the system's frame"}
          },
          additionalProperties: false,
          required: %w[system at pos]
        })
      end
    end
  end
end
