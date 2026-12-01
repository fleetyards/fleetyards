# frozen_string_literal: true

module V1
  module Schemas
    module Fleets
      module Awards
        class FleetMembershipAward
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              id: {type: :string, format: :uuid},
              award: ::V1::Schemas::Fleets::Awards::FleetAward,
              note: {type: [:string, :null]},
              awardedAt: {type: :string, format: "date-time"},
              expiresAt: {type: [:string, :null], format: "date-time"},
              expired: {type: :boolean, description: "An expired qualification stays on record but no longer counts"},
              awardedBy: {anyOf: [::Shared::V1::Schemas::UserRefRequired, {type: :null}]},
              createdAt: {type: :string, format: "date-time"},
              updatedAt: {type: :string, format: "date-time"}
            },
            additionalProperties: false,
            required: %w[id award note awardedAt expiresAt expired awardedBy createdAt updatedAt]
          })
        end
      end
    end
  end
end
