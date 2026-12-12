# frozen_string_literal: true

module V1
  module Schemas
    # Where one crate of a position stands in the inventory's 3D view.
    class InventoryStockPlacement
      include OpenapiRuby::Components::Base

      schema({
        type: :object,
        properties: {
          # The hold it stands in, as the view names it.
          hold: {type: :string},
          # Its corner cell, along the hold's length, width and height.
          x: {type: :integer, minimum: 0},
          y: {type: :integer, minimum: 0},
          z: {type: :integer, minimum: 0},
          # Turned across the hold rather than along it.
          rotated: {type: :boolean},
          # In SCU, telling which of the position's crates it is.
          size: {type: :integer, minimum: 1}
        },
        additionalProperties: false,
        required: %w[hold x y z rotated size]
      })
    end
  end
end
