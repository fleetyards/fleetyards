# frozen_string_literal: true

module V1
  module Schemas
    module Hangar
      class OwnedComponent
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            componentId: {type: :string, format: :uuid},
            quantity: {type: :integer, minimum: 1},
            inventory: {
              allOf: [::V1::Schemas::InventoryRef],
              description: "Where it is kept. Left out for a component synced from the RSI hangar"
            },
            crafted: ::V1::Schemas::Vehicles::VehicleLoadoutItemCrafted
          },
          additionalProperties: false,
          required: %w[componentId quantity]
        })
      end
    end
  end
end
