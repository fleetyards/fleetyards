# frozen_string_literal: true

module V1
  module Schemas
    module Hangar
      # A session's answer with the names a client shows when it asks the player
      # which ship it was or offers to add one, so it needs no second request.
      class GameSyncNamedResult
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            sessionId: {type: :string, description: "The session id the client sent"},
            status: ::V1::Schemas::Enums::GameSyncSessionStatusEnum,
            vehicleId: {type: [:string, :null], format: :uuid, description: "Where it was logged"},
            logEntryId: {type: [:string, :null], format: :uuid},
            candidates: {
              type: :array, description: "The hangar ships to pick from, on an ambiguous result",
              items: {
                type: :object,
                properties: {
                  id: {type: :string, format: :uuid},
                  name: {type: :string}
                },
                additionalProperties: false,
                required: %w[id name]
              }
            },
            model: {
              type: :object, description: "The matched model; left out when logged or unmatched",
              properties: {
                id: {type: :string, format: :uuid},
                name: {type: :string},
                slug: {type: :string}
              },
              additionalProperties: false,
              required: %w[id name slug]
            }
          },
          additionalProperties: false,
          required: %w[sessionId status candidates]
        })
      end
    end
  end
end
