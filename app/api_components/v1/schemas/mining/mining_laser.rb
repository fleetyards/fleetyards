# frozen_string_literal: true

module V1
  module Schemas
    module Mining
      # A ship or vehicle mining head and what it brings to a crack.
      class MiningLaser
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            slug: {type: :string},
            name: {type: :string},
            size: {type: :string},
            manufacturer: {type: [:string, :null]},
            category: ::V1::Schemas::Enums::MiningCategoryEnum,
            fracturePower: {type: :number},
            # Percent change to the rock's resistance, as the game prints it.
            resistanceModifier: {type: [:number, :null]},
            moduleSlots: {type: :integer},
            models: {type: :array, items: ::V1::Schemas::Mining::MiningLink}
          },
          additionalProperties: false,
          required: %w[slug name size manufacturer category fracturePower resistanceModifier moduleSlots models]
        })
      end
    end
  end
end
