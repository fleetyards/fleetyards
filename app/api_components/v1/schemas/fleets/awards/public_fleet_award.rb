# frozen_string_literal: true

module V1
  module Schemas
    module Fleets
      module Awards
        # An award as the public sees it: the award and how many members hold
        # it now, never who.
        class PublicFleetAward
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              id: {type: :string, format: :uuid},
              kind: ::V1::Schemas::Enums::FleetAwardKindEnum,
              name: {type: :string},
              description: {type: [:string, :null]},
              color: {type: [:string, :null]},
              symbol: ::V1::Schemas::Enums::NullableFleetAwardSymbolEnum,
              trackId: {type: [:string, :null], format: :uuid},
              catalogueKey: {type: [:string, :null]},
              icon: {anyOf: [::Shared::V1::Schemas::MediaFile, {type: :null}]},
              holderCount: {type: :integer},
              createdAt: {type: :string, format: "date-time"},
              updatedAt: {type: :string, format: "date-time"}
            },
            additionalProperties: false,
            required: %w[id kind name description color symbol trackId catalogueKey icon holderCount createdAt updatedAt]
          })
        end
      end
    end
  end
end
