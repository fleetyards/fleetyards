# frozen_string_literal: true

module V1
  module Schemas
    module Models
      module Modules
        class ModelModule
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              id: {type: :string, format: :uuid},
              name: {type: :string},
              slug: {type: :string},
              description: {type: :string},
              hasStoreImage: {type: :boolean},

              scKey: {type: :string},

              metrics: Shared::V1::Schemas::ModelModuleMetrics,

              cargoHolds: {type: :array, items: ::Shared::V1::Schemas::CargoHold},

              availability: Shared::V1::Schemas::ItemAvailability,

              media: Shared::V1::Schemas::StoreImageMedia,
              pledgePrice: {type: :number},
              productionStatus: {type: :string},

              manufacturer: {"$ref": "#/components/schemas/Manufacturer"},

              slot: {type: :string, description: "Module slot identifier (hardpoint sc_name). Present when fetched via a model's modules endpoint."},
              stock: {type: :boolean, description: "Whether the hull comes with this module from the factory. Present when fetched via a model's modules endpoint."},
              holoUrl: {type: [:string, :null], description: "The module's holo, with its origin on the slot it fits. Present when fetched via a model's modules endpoint."},
              holoTexturedUrl: {type: :string, description: "The same holo with the module's own textures. Present when fetched via a model's modules endpoint."},

              angledView: {
                description: "The render of the module's part in the game files, where it has one. Present when fetched via a model's modules endpoint.",
                allOf: [::Shared::V1::Schemas::MediaFile]
              },

              hardpoints: {type: :array, items: ::Shared::V1::Schemas::Hardpoint},

              createdAt: {type: :string, format: "date-time"},
              updatedAt: {type: :string, format: "date-time"}
            },
            additionalProperties: false,
            required: %w[id name slug availability media createdAt updatedAt]
          })
        end
      end
    end
  end
end
