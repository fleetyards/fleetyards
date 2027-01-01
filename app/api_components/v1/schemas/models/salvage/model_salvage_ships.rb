# frozen_string_literal: true

module V1
  module Schemas
    module Models
      module Salvage
        class ModelSalvageShips
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              salvagers: {type: :array, items: ModelSalvageShip}
            },
            additionalProperties: false,
            required: %w[salvagers]
          })
        end
      end
    end
  end
end
