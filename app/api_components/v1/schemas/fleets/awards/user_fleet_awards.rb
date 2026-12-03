# frozen_string_literal: true

module V1
  module Schemas
    module Fleets
      module Awards
        # One fleet's awards on a member's public profile.
        class UserFleetAwards
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              fleet: {
                type: :object,
                properties: {
                  name: {type: :string},
                  slug: {type: :string},
                  logo: {anyOf: [::Shared::V1::Schemas::MediaFile, {type: :null}]}
                },
                required: %w[name slug logo]
              },
              awards: {
                type: :array,
                items: {
                  type: :object,
                  properties: {
                    award: ::V1::Schemas::Fleets::Awards::FleetAward,
                    awardedAt: {type: :string, format: "date-time"}
                  },
                  required: %w[award awardedAt]
                }
              }
            },
            required: %w[fleet awards]
          })
        end
      end
    end
  end
end
