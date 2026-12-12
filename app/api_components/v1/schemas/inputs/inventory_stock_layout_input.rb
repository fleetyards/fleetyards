# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      # Every crate the player stood by hand, for the positions they saw.
      class InventoryStockLayoutInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            # The positions the layout covers. Each keeps only the placements
            # sent for it; any other is left as it is.
            positionIds: {type: :array, items: {type: :string, format: :uuid}, maxItems: 2000},
            placements: {type: :array, items: ::V1::Schemas::Inputs::InventoryStockPlacementInput}
          },
          additionalProperties: false,
          required: %w[positionIds placements]
        })
      end
    end
  end
end
