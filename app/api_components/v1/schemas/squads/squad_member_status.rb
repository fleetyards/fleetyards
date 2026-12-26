# frozen_string_literal: true

module V1
  module Schemas
    module Squads
      # One member's vitals as the overlay reads them from the game. Every
      # field is rebuilt and clamped by the server before it is shared.
      class SquadMemberStatus
        include OpenapiRuby::Components::Base

        GAUGE = {
          anyOf: [
            {
              type: :object,
              properties: {
                current: {type: :number, minimum: 0},
                max: {type: :number, minimum: 0}
              },
              additionalProperties: false,
              required: %w[current max]
            },
            {type: :null}
          ]
        }.freeze

        schema({
          type: :object,
          properties: {
            condition: {type: :string, enum: %w[ok downed dead unknown]},
            since: {type: [:string, :null], format: "date-time", description: "When the member went down or died; null while ok"},
            health: GAUGE,
            oxygen: GAUGE,
            heartRate: {type: [:integer, :null], minimum: 0},
            breathable: {type: [:boolean, :null]},
            ship: {
              anyOf: [
                {
                  type: :object,
                  properties: {
                    className: {type: :string, description: "The game's class name, matching a model's scKey"},
                    hull: {type: [:number, :null], minimum: 0, maximum: 1},
                    shields: {type: [:number, :null], minimum: 0, maximum: 1},
                    underFire: {type: [:boolean, :null], description: "Whether the ship was hit within the last few seconds; null when the sender cannot tell"}
                  },
                  additionalProperties: false,
                  required: %w[className]
                },
                {type: :null}
              ],
              description: "Null on foot"
            },
            location: {
              anyOf: [
                {
                  type: :object,
                  properties: {
                    id: {type: :string},
                    displayName: {type: [:string, :null]}
                  },
                  additionalProperties: false,
                  required: %w[id]
                },
                {type: :null}
              ],
              description: "The deepest entry of the game's location hierarchy, sent only when the member shares it"
            }
          },
          additionalProperties: false,
          required: %w[condition]
        })
      end
    end
  end
end
