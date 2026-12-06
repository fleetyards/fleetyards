# frozen_string_literal: true

module V1
  module Schemas
    module Fleets
      module Handbook
        class FleetHandbookPage
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              id: {type: :string, format: :uuid},
              title: {type: :string},
              body: {type: [:string, :null]},
              minFleetRole: {anyOf: [::V1::Schemas::Fleets::Handbook::FleetHandbookRoleRestriction, {type: :null}]},
              minFleetAward: {anyOf: [::V1::Schemas::Fleets::Handbook::FleetHandbookRankRestriction, {type: :null}]},
              author: {anyOf: [::V1::Schemas::UserRefWithAvatar, {type: :null}]},
              createdAt: {type: :string, format: "date-time"},
              updatedAt: {type: :string, format: "date-time"}
            },
            additionalProperties: false,
            required: %w[id title body minFleetRole minFleetAward author createdAt updatedAt]
          })
        end
      end
    end
  end
end
