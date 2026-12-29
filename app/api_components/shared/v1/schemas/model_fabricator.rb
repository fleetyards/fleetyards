# frozen_string_literal: true

module Shared
  module V1
    module Schemas
      # The item fabricator built into a ship.
      class ModelFabricator
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            name: {type: :string},
            # Absent for a fabricator that crafts nothing faster.
            bonus: ::Shared::V1::Schemas::ModelFabricatorBonus
          },
          additionalProperties: false,
          required: %w[name]
        })
      end
    end
  end
end
