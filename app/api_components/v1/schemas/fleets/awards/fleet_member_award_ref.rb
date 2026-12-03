# frozen_string_literal: true

module V1
  module Schemas
    module Fleets
      module Awards
        # An award on a roster row, by id: the reader resolves it against the
        # fleet's awards it already has.
        class FleetMemberAwardRef
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              id: {type: :string, format: :uuid},
              awardId: {type: :string, format: :uuid},
              expiresAt: {type: [:string, :null], format: "date-time"},
              expired: {type: :boolean}
            },
            additionalProperties: false,
            required: %w[id awardId expiresAt expired]
          })
        end
      end
    end
  end
end
