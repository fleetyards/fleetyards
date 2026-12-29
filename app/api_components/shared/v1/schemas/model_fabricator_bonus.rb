# frozen_string_literal: true

module Shared
  module V1
    module Schemas
      class ModelFabricatorBonus
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            category: ::Shared::V1::Schemas::Enums::FabricatorBonusCategoryEnum,
            # On the crafting time, so 0.7 is 30% faster.
            timeMultiplier: {type: :number}
          },
          additionalProperties: false,
          required: %w[category timeMultiplier]
        })
      end
    end
  end
end
