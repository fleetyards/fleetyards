# frozen_string_literal: true

module Shared
  module V1
    module Schemas
      # A box in the 1.25 m cells of a cargo grid, length first and height last.
      class ComponentGridCells
        include OpenapiRuby::Components::Base

        schema({
          type: [:object, :null],
          properties: {
            x: {type: :integer},
            y: {type: :integer},
            z: {type: :integer}
          },
          required: %w[x y z],
          additionalProperties: false
        })
      end
    end
  end
end
