# frozen_string_literal: true

module V1
  module Schemas
    module Hangar
      # A hangar ship with a place set for where it was left.
      class HangarStarmapShip
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            vehicleId: {type: :string, format: :uuid},
            name: {type: [:string, :null]},
            modelName: {type: [:string, :null]},
            modelSlug: {type: [:string, :null]},
            angledView: {
              anyOf: [::Shared::V1::Schemas::MediaFile, {type: :null}],
              description: "The model's angled view, coloured where there is one"
            },
            locationSyncedAt: {
              type: [:string, :null], format: "date-time",
              description: "When the game sync set the place; null where the owner set it"
            },
            location: ::Shared::V1::Schemas::LocationLink,
            path: {
              type: :array, items: {type: :string, format: :uuid},
              description: "The place and every place it lies in, nearest first"
            }
          },
          additionalProperties: false,
          required: %w[vehicleId name modelName modelSlug angledView locationSyncedAt location path]
        })
      end
    end
  end
end
