# frozen_string_literal: true

module V1
  module Schemas
    module Fleets
      module Logistics
        class FleetInventoryStockItem
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              id: {type: :string, format: :uuid},
              slug: {type: :string},
              name: {type: :string},
              category: {type: :string},
              unit: {type: :string},
              quality: {type: :integer},
              qualityMin: {type: :integer},
              qualityMax: {type: :integer},
              netQuantity: {type: :number},
              # What it takes up in a hold, where anything says.
              volumeScu: {type: [:number, :null]},

              # The catalogue record the position's entries point at, where
              # they agree on one. A position's own name is whatever the
              # owner typed, so this is the only thing a caller can match on.
              item: ::V1::Schemas::InventoryStockItemRef,
              # That record's picture: a component or a piece of equipment by
              # its angled render, falling back to the store image.
              image: ::Shared::V1::Schemas::MediaFile,
              # Present on a crafted part only.
              crafted: ::V1::Schemas::InventoryCraftedRef,
              inventory: ::V1::Schemas::InventoryRef,
              # Who carries the lot, largest share first, the unassigned share
              # last.
              holders: {type: :array, items: ::V1::Schemas::Fleets::Logistics::FleetInventoryStockHolder}
            },
            required: %w[id name category unit netQuantity]
          })
        end
      end
    end
  end
end
