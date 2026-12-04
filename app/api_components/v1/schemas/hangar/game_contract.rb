# frozen_string_literal: true

module V1
  module Schemas
    module Hangar
      # The contract the player tracks in game. Null when none is tracked.
      class GameContract
        include OpenapiRuby::Components::Base

        schema({
          type: [:object, :null],
          properties: {
            contractId: {type: [:string, :null]},
            title: {type: [:string, :null]},
            giverName: {type: [:string, :null]},
            currentObjective: {type: [:string, :null]},
            objectivesCompleted: {type: [:integer, :null]},
            objectivesTotal: {type: [:integer, :null]},
            endsAt: {type: [:string, :null], format: "date-time"}
          },
          additionalProperties: false,
          required: %w[contractId title giverName currentObjective objectivesCompleted objectivesTotal endsAt]
        })
      end
    end
  end
end
