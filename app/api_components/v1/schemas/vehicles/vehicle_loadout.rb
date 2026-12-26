# frozen_string_literal: true

module V1
  module Schemas
    module Vehicles
      class VehicleLoadout
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            id: {type: :string, format: :uuid},
            name: {type: :string},
            modelId: {type: :string, format: :uuid},
            active: {type: :boolean, description: "Whether the ship it was read through flies it; read on its own, whether any of the owner's ships does"},
            public: {type: :boolean},
            listed: {type: :boolean, description: "Listed on the public loadouts page, with the owner's name"},
            kind: ::V1::Schemas::Enums::VehicleLoadoutKindEnum,
            system: {type: :boolean, description: "A fitting the game ships on the model. Nobody owns it, and nobody can change it"},
            url: {type: :string},
            urlSource: {type: :string},
            paint: ::V1::Schemas::Loadouts::LoadoutPaint,
            items: {type: :array, items: ::V1::Schemas::Vehicles::VehicleLoadoutItem},
            powerPresets: {type: :array, items: ::V1::Schemas::Vehicles::PowerPreset},
            contracts: {
              type: :array, items: ::V1::Schemas::Loadouts::LoadoutContract,
              description: "The contracts that reward a system loadout. Only given where the loadouts the game ships on a model are listed"
            },
            createdAt: {type: :string, format: "date-time"},
            updatedAt: {type: :string, format: "date-time"}
          },
          additionalProperties: false,
          required: %w[id modelId active public listed kind system items powerPresets createdAt updatedAt]
        })
      end
    end
  end
end
