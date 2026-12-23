# frozen_string_literal: true

module V1
  module Schemas
    module Squads
      class Squad
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            code: {type: :string, pattern: "^[2-9A-HJKMNP-Z]{6}$"},
            createdById: {type: [:string, :null], format: :uuid},
            createdAt: {type: [:string, :null], format: "date-time"},
            expiresAt: {type: [:string, :null], format: "date-time"},
            event: {
              anyOf: [::V1::Schemas::Squads::SquadEventRef, {type: :null}],
              description: "The fleet event this squad was opened for"
            },
            members: {type: :array, items: ::V1::Schemas::Squads::SquadMember}
          },
          additionalProperties: false,
          required: %w[code members]
        })
      end
    end
  end
end
