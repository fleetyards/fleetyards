# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      class GameSyncQuantumJumpInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            at: {type: :string, format: "date-time"},
            destination: GameLocationNodeInput
          },
          additionalProperties: false
        })
      end
    end
  end
end
