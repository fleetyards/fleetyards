# frozen_string_literal: true

module V1
  module Schemas
    module Models
      module Salvage
        # The salvage ships that can work this hull. `hullRadius` is null, and
        # the list empty, for a hull with no dimensions to measure.
        class ModelSalvagers
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              hullRadius: {type: [:number, :null]},
              salvagers: {type: :array, items: ModelSalvager}
            },
            additionalProperties: false,
            required: %w[hullRadius salvagers]
          })
        end
      end
    end
  end
end
