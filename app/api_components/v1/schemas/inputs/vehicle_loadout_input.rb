# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      class VehicleLoadoutInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            name: {type: [:string, :null]},
            kind: ::V1::Schemas::Enums::VehicleLoadoutKindEnum,
            url: {type: [:string, :null]},
            public: {type: :boolean, description: "Shown on the ships that fly it in the owner's public hangar"},
            listed: {type: :boolean, description: "Listed on the public loadouts page, with the owner's name. Fleetyards loadouts only"},
            modelPaintId: {type: [:string, :null], format: :uuid, description: "A paint of the ship, worn while it flies the loadout. Fleetyards loadouts only"},
            items: {type: :array, items: ::V1::Schemas::Inputs::VehicleLoadoutItemInput},
            powerPresets: {
              type: :array,
              items: ::V1::Schemas::Vehicles::PowerPreset,
              maxItems: ::VehicleLoadout::MAX_POWER_PRESETS,
              description: "Replaces every saved preset"
            }
          },
          additionalProperties: false
        })
      end
    end
  end
end
