# frozen_string_literal: true

module V1
  module Schemas
    module Mining
      class LocationDepositOre
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            slug: {type: :string},
            name: {type: :string},
            minPercentage: {type: :number},
            maxPercentage: {type: :number}
          },
          additionalProperties: false,
          required: %w[slug name minPercentage maxPercentage]
        })
      end
    end
  end
end
