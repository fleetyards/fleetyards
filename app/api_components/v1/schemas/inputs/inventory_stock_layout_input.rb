# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      # Every crate the player stood by hand. A position left out has none.
      class InventoryStockLayoutInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            placements: {type: :array, items: ::V1::Schemas::Inputs::InventoryStockPlacementInput}
          },
          additionalProperties: false,
          required: %w[placements]
        })
      end
    end
  end
end
