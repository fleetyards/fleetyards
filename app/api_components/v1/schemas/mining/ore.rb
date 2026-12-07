# frozen_string_literal: true

module V1
  module Schemas
    module Mining
      class Ore
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            id: {type: :string, format: :uuid},
            slug: {type: :string},
            name: {type: :string},
            # The tools the rocks that carry it are mined with.
            categories: {type: :array, items: ::V1::Schemas::Enums::MiningCategoryEnum},
            resistance: {type: [:number, :null]},
            instability: {type: [:number, :null]},
            commodity: {anyOf: [::V1::Schemas::LocationResourceCommodity, {type: :null}]}
          },
          additionalProperties: false,
          required: %w[id slug name categories resistance instability commodity]
        })
      end
    end
  end
end
