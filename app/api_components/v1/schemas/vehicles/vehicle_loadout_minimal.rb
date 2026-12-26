# frozen_string_literal: true

module V1
  module Schemas
    module Vehicles
      class VehicleLoadoutMinimal
        include OpenapiRuby::Components::Base

        # "Minimal" is about the omitted hardpoints: api/v1/vehicle_loadouts/base
        # renders every other field it has, including the shared timestamps, so
        # those belong here too.
        schema({
          type: :object,
          properties: {
            id: {type: :string, format: :uuid},
            name: {type: :string},
            modelId: {type: :string, format: :uuid},
            active: {type: :boolean, description: "Whether the ship it was read through flies it; read on its own, whether any of the owner's ships does"},
            public: {type: :boolean},
            kind: ::V1::Schemas::Enums::VehicleLoadoutKindEnum,
            system: {type: :boolean, description: "A fitting the game ships on the model. Nobody owns it, and nobody can change it"},
            url: {type: :string},
            urlSource: {type: :string},
            paint: ::V1::Schemas::Loadouts::LoadoutPaint,
            items: {type: :array, items: ::V1::Schemas::Vehicles::VehicleLoadoutItem},
            powerPresets: {type: :array, items: ::V1::Schemas::Vehicles::PowerPreset},
            createdAt: {type: :string, format: "date-time"},
            updatedAt: {type: :string, format: "date-time"}
          },
          additionalProperties: false,
          required: %w[id name modelId active public kind system items powerPresets createdAt updatedAt]
        })
      end
    end
  end
end
