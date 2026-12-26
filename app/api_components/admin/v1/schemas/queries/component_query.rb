# frozen_string_literal: true

module Admin
  module V1
    module Schemas
      module Queries
        class ComponentQuery
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              nameCont: {type: :string},
              storeImageBlank: {type: :boolean},
              currentVersion: {type: :boolean, default: true},
              idIn: {type: :array, items: {type: :string, format: :uuid}},
              nameIn: {type: :array, items: {type: :string}},
              categoryIn: {type: :array, items: {type: :string}},
              manufacturerIdIn: {type: :array, items: {type: :string, format: :uuid}},

              # Compared against the same best-of-that-direction figure the
              # payload exposes as `buyPrice`/`sellPrice`.
              buyPriceGteq: {type: :number},
              buyPriceLteq: {type: :number},
              sellPriceGteq: {type: :number},
              sellPriceLteq: {type: :number},

              s: {anyOf: [{
                type: :array, items: ::Admin::V1::Schemas::Sorts::ComponentSortEnum
              }, ::Admin::V1::Schemas::Sorts::ComponentSortEnum]},
              sorts: {anyOf: [{
                type: :array, items: ::Admin::V1::Schemas::Sorts::ComponentSortEnum
              }, ::Admin::V1::Schemas::Sorts::ComponentSortEnum]}
            },
            additionalProperties: false,
            example: {}
          })
        end
      end
    end
  end
end
