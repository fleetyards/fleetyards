# frozen_string_literal: true

module V1
  module Schemas
    module Hangar
      class GameSyncResult
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            sessions: {type: :array, items: GameSyncSessionResult},
            results: {
              type: :array, items: GameSyncNamedResult,
              description: "The same answers as `sessions`, with the names to show the player"
            },
            unmatchedLocations: {type: :array, items: GameLocationNode},
            walletStored: {type: :boolean},
            contractStored: {type: :boolean}
          },
          additionalProperties: false,
          required: %w[sessions results unmatchedLocations walletStored contractStored]
        })
      end
    end
  end
end
