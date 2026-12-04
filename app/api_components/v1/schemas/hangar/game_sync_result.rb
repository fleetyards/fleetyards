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
            unmatchedLocations: {type: :array, items: GameLocationNode},
            walletStored: {type: :boolean},
            contractStored: {type: :boolean}
          },
          additionalProperties: false,
          required: %w[sessions unmatchedLocations walletStored contractStored]
        })
      end
    end
  end
end
