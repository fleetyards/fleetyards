# frozen_string_literal: true

module V1
  module Schemas
    module Hangar
      class GameState
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            uecBalance: {type: [:integer, :null]},
            uecBalanceAt: {type: [:string, :null], format: "date-time"},
            contract: GameContract,
            contractAt: {type: [:string, :null], format: "date-time"}
          },
          additionalProperties: false,
          required: %w[uecBalance uecBalanceAt contract contractAt]
        })
      end
    end
  end
end
