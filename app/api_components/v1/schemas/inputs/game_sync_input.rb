# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      # A batch from the overlay. `wallet` and `contract` are only stored when
      # the token carries `game:wallet` / `game:contract`. `channel` and
      # `gameVersion` hold for every session that names none of its own; a
      # session without a channel from either place is answered as invalid.
      class GameSyncInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            client: GameSyncClientInput,
            gameVersion: {type: [:string, :null], maxLength: 50},
            channel: ::V1::Schemas::Enums::GameChannelEnum,
            sessions: {type: :array, items: GameSyncSessionInput, maxItems: 100},
            wallet: GameSyncWalletInput,
            contract: GameSyncContractInput
          },
          additionalProperties: false
        })
      end
    end
  end
end
