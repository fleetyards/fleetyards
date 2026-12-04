# frozen_string_literal: true

module V1
  module Schemas
    module Hangar
      class GameSyncSessionResult
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            id: {type: :string, description: "The session id the client sent"},
            outcome: ::V1::Schemas::Enums::GameSyncSessionOutcomeEnum,
            vehicleId: {type: [:string, :null], format: :uuid, description: "Where it was logged"},
            logEntryId: {type: [:string, :null], format: :uuid},
            vehicleIds: {
              type: [:array, :null], items: {type: :string, format: :uuid},
              description: "The hangar ships of that model to pick from, on an ambiguous result"
            },
            modelId: {type: [:string, :null], format: :uuid, description: "The matched model, to offer adding it"},
            heldAsLoaner: {type: [:boolean, :null], description: "The hangar holds the model as a loaner"}
          },
          additionalProperties: false,
          required: %w[id outcome]
        })
      end
    end
  end
end
