# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      class InventoryStockPlacementInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            positionId: {type: :string, format: :uuid},
            hold: {type: :string, maxLength: 100},
            x: {type: :integer, minimum: 0},
            y: {type: :integer, minimum: 0},
            z: {type: :integer, minimum: 0},
            rotated: {type: :boolean},
            size: {type: :integer, minimum: 1}
          },
          additionalProperties: false,
          required: %w[positionId hold x y z rotated size]
        })
      end
    end
  end
end
