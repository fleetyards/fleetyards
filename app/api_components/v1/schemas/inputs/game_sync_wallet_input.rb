# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      class GameSyncWalletInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            uecBalance: {type: :integer, minimum: 0},
            at: {type: :string, format: "date-time"}
          },
          additionalProperties: false,
          required: %w[uecBalance at]
        })
      end
    end
  end
end
