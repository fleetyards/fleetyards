# frozen_string_literal: true

module V1
  module Schemas
    module Hangar
      # Where the player's latest live flight synced from the game ended.
      class HangarStarmapLastSeen
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            location: ::Shared::V1::Schemas::LocationLink,
            path: {
              type: :array, items: {type: :string, format: :uuid},
              description: "The place and every place it lies in, nearest first"
            },
            at: {type: :string, format: "date-time"}
          },
          additionalProperties: false,
          required: %w[location path at]
        })
      end
    end
  end
end
