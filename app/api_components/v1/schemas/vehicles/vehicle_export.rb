# frozen_string_literal: true

module V1
  module Schemas
    module Vehicles
      class VehicleExport
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            name: {type: :string},
            slug: {type: :string},
            shipCode: {type: :string},
            manufacturerName: {type: :string},
            manufacturerCode: {type: :string},
            paintSlugs: {type: :array, items: {type: :string}},
            shipName: {type: :string},
            shipSerial: {type: :string},
            wanted: {type: :boolean},
            boughtVia: ::Shared::V1::Schemas::Enums::BoughtViaEnum,
            flagship: {type: :boolean},
            public: {type: :boolean},
            saleNotify: {type: :boolean},
            nameVisible: {type: :boolean},
            groups: {type: :array, items: {type: :string}},
            modules: {type: :array, items: {type: :string}},
            upgrades: {type: :array, items: {type: :string}},
            snubCraftSwaps: {
              type: :array,
              items: {
                type: :object,
                properties: {replaces: {type: :string}, with: {type: :string}},
                additionalProperties: false,
                required: %w[replaces with]
              }
            }
          },
          additionalProperties: false,
          required: %w[
            name slug manufacturerName wanted flagship public saleNotify
            nameVisible groups modules upgrades
          ]
        })
      end
    end
  end
end
