# frozen_string_literal: true

module Shared
  module V1
    module Schemas
      # The medical beds the rooms of a ship or module hold.
      class MedicalBeds
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            tiers: {type: :array, items: ::Shared::V1::Schemas::MedicalBedTier},
            # How many of them a player can respawn at.
            respawnBeds: {type: :integer}
          },
          additionalProperties: false,
          required: %w[tiers respawnBeds]
        })
      end
    end
  end
end
