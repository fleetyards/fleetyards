# frozen_string_literal: true

module V1
  module Schemas
    module Models
      module Salvage
        # Every measured hull against this ship's salvage arm, smallest first.
        # Both radii are null and the list empty for a ship without one.
        class ModelSalvageTargets
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              disintegrationMaxRadius: {type: [:number, :null]},
              fractureMaxRadius: {type: [:number, :null]},
              targets: {type: :array, items: ModelSalvageTarget}
            },
            additionalProperties: false,
            required: %w[disintegrationMaxRadius fractureMaxRadius targets]
          })
        end
      end
    end
  end
end
