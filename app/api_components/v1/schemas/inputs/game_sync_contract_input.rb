# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      # Null when the player tracks no contract any more.
      class GameSyncContractInput
        include OpenapiRuby::Components::Base

        schema({
          type: [:object, :null],
          properties: {
            contractId: {type: [:string, :null], maxLength: 255},
            title: {type: [:string, :null], maxLength: 255},
            giverName: {type: [:string, :null], maxLength: 255},
            currentObjective: {type: [:string, :null], maxLength: 1000},
            objectivesCompleted: {type: [:integer, :null], minimum: 0},
            objectivesTotal: {type: [:integer, :null], minimum: 0},
            endsAt: {type: [:string, :null], format: "date-time"},
            at: {type: :string, format: "date-time"}
          },
          additionalProperties: false,
          required: %w[at]
        })
      end
    end
  end
end
